import os
import time
import mimetypes
import subprocess
import tempfile
import uuid
from pathlib import Path
from typing import List, Optional, Tuple

import requests

from google import genai
from google.genai import types
from pydantic import BaseModel


# ============================================================
# CONFIGURATION
# ============================================================

API_KEY = os.getenv("GEMINI_API_KEY")

if not API_KEY:
    raise RuntimeError(
        "GEMINI_API_KEY environment variable is not set."
    )


client = genai.Client(
    api_key=API_KEY,
    http_options=types.HttpOptions(
        timeout=120_000
    ),
)


# ============================================================
# GEMINI MODEL CONFIGURATION
# ============================================================

# Primary model used for normal validation.
PRIMARY_MODEL = "gemini-3.5-flash-lite"

# Emergency fallback models.
#
# These are ONLY attempted if the primary model fails
# with a temporary/capacity/availability type of error.
FALLBACK_MODELS = [
    "gemini-3.5-flash",
    "gemini-3.6-flash",
    "gemini-3.7-flash",
    "gemini-3.8-flash",
]


# ============================================================
# RESUMABLE UPLOAD SETTINGS
# ============================================================

GEMINI_UPLOAD_URL = (
    "https://generativelanguage.googleapis.com/"
    "upload/v1beta/files"
)

# 8 MB chunks.
UPLOAD_CHUNK_SIZE = 8 * 1024 * 1024

UPLOAD_TIMEOUT = 180

UPLOAD_MAX_RETRIES = 5


# ============================================================
# VIDEO PROCESSING SETTINGS
# ============================================================

VIDEO_PROCESSING_TIMEOUT = 20 * 60

PROCESSING_POLL_INTERVAL = 5


# ============================================================
# GEMINI PROXY SETTINGS
# ============================================================
#
# The original uploaded video is NEVER modified.
#
# Large videos are converted locally using FFmpeg into a
# temporary smaller MP4 used only for Gemini validation.
#
# Original video:
#
#   backend/videos/...
#
# Gemini proxy:
#
#   Windows temporary directory
#
# Thresholds:
#
# < 50 MB
#       -> original video
#
# 50-100 MB
#       -> 720p light proxy
#
# 100-300 MB
#       -> 480p standard proxy
#
# > 300 MB
#       -> 480p strong proxy
#
# ============================================================

PROXY_THRESHOLD_MB = 50

MEDIUM_VIDEO_THRESHOLD_MB = 100

LARGE_VIDEO_THRESHOLD_MB = 300


# ============================================================
# GENERATION RETRY SETTINGS
# ============================================================

PRIMARY_MODEL_ATTEMPTS = 1

PRIMARY_MODEL_RETRY_DELAY = 3

FALLBACK_MODEL_ATTEMPTS = 1

GENERATION_TIMEOUT = 90

GENERATION_THINKING_LEVEL = "low"


# ============================================================
# STRUCTURED VALIDATION RESULT
# ============================================================

class SkillValidationResult(BaseModel):

    isSkillVideo: bool

    skill: Optional[str] = None

    category: Optional[str] = None

    confidence: float

    genuineUserContribution: bool

    hasLearningValue: bool

    demonstrationType: str

    detectedActivities: List[str]

    visualEvidence: List[str]

    audioEvidence: List[str]

    demonstrationEvidence: List[str]

    rejectionReasons: List[str]

    explanation: str

    recommendedDecision: str


# ============================================================
# GEMINI VALIDATION PROMPT
# ============================================================

VALIDATION_PROMPT = r"""
You are the AI validation engine for a general-purpose Skill Exchange
platform.

Your task is to decide whether the submitted video is a genuine,
relevant contribution of a DEMONSTRABLE SKILL.

The platform accepts essentially ANY demonstrable skill:
technical, practical, academic, creative, artistic, physical,
professional, hobby-related, specialized, uncommon, or unfamiliar.

Do NOT judge whether the person is a professional or expert.

============================================================
CORE QUESTION
============================================================

Ask:

"Does this video provide genuine, relevant evidence of a demonstrable
skill that another user could reasonably learn from, practice from,
evaluate, or benefit from?"

============================================================
APPROVE
============================================================

APPROVE when the video clearly demonstrates a real skill.

Valid examples include:

- instructional tutorials
- practical demonstrations
- technique demonstrations
- skill walkthroughs
- process demonstrations
- genuine skill showcases
- a person explaining AND demonstrating a skill
- a person demonstrating a skill without much speech
- beginner or amateur demonstrations
- uncommon or specialized skills

The video does NOT need to be professionally produced.

Do NOT reject simply because:
- the person is a beginner
- the technique is imperfect
- the camera quality is poor
- mistakes occur
- the result is not professional

============================================================
SKILL EVIDENCE
============================================================

Distinguish:

1. ACTIVITY
   What is happening?

2. SKILL
   What ability, technique, knowledge, or process is actually being
   demonstrated?

3. PLATFORM RELEVANCE
   Is this genuinely useful as a Skill Exchange contribution?

An object alone is NOT evidence of skill.

Examples:

Person + football does NOT automatically mean football skill.

Person + guitar does NOT automatically mean guitar skill.

Person + microphone does NOT automatically mean singing skill.

Person must actually demonstrate the relevant ability.

============================================================
REJECT
============================================================

REJECT when the video clearly fails the Skill Exchange requirements.

Examples:

- random vlog
- unrelated content
- person only talking about a skill without demonstrating it
- object shown without actual skill demonstration
- movie or TV clip
- professional sports broadcast
- sports highlight package
- concert recording
- music video
- celebrity performance
- professional competition footage
- compilation video
- fan edit
- apparently reused social-media footage
- another person's performance presented as the submission
- insufficient evidence of an actual skill

For reused footage, use cautious wording.

Do NOT claim copyright infringement or theft unless clearly established.

Use wording such as:

"appears to be reused entertainment footage"

or:

"appears to be a recorded professional performance rather than an
original user demonstration."

============================================================
IMPORTANT EXAMPLES
============================================================

A person demonstrates how to curve a football:
APPROVE.

A television recording of a professional football match:
REJECT.

A person records themselves playing guitar and demonstrates a chord
technique:
APPROVE.

A professional concert recording:
REJECT.

A person records themselves singing as their own demonstration:
POTENTIALLY APPROVE.

A person talks about programming without showing code, implementation,
process, or result:
LIKELY REJECT.

A person demonstrates a programming project and explains it:
APPROVE.

A person stands beside a guitar without playing:
REJECT.

A person demonstrates an unfamiliar technical skill:
DO NOT reject merely because it is unfamiliar.
Identify the skill as accurately as possible.

============================================================
VIDEO-WIDE EVIDENCE
============================================================

Consider the video as a whole.

Use evidence such as:

- repeated actions
- controlled movements
- technique
- process progression
- tool manipulation
- task execution
- connected explanation
- visible result
- audio instructions
- consistent behavior
- context
- editing patterns
- signs of reused footage
- whether the submitter appears to be the contributor

Do NOT base the decision only on one object or isolated frame.

============================================================
CONFIDENCE
============================================================

confidence must be between 0.0 and 1.0.

Use high confidence when evidence is strong and consistent.

Use lower confidence when:

- the skill is ambiguous
- the demonstration is incomplete
- video quality prevents reliable analysis
- the source appears suspicious but cannot be established confidently

============================================================
DECISION
============================================================

recommendedDecision MUST be exactly one of:

"APPROVE"
"REJECT"
"REVIEW"

APPROVE:
Clearly a genuine Skill Exchange contribution.

REJECT:
Clearly fails the platform requirements.

REVIEW:
Evidence is genuinely ambiguous and human review is safer.

============================================================
OUTPUT
============================================================

Return ONLY structured JSON matching the supplied schema.

Do not include markdown.

Do not invent evidence.

Keep all evidence grounded in what is actually visible or audible.
"""


# ============================================================
# TEMPORARY ERROR DETECTION
# ============================================================

def is_temporary_error(error) -> bool:

    text = str(error).lower()

    temporary_signals = [
        "503",
        "unavailable",
        "high demand",
        "overloaded",
        "429",
        "resource_exhausted",
        "rate limit",
        "too many requests",
        "internal server error",
        "deadline exceeded",
        "timeout",
        "temporarily unavailable",
    ]

    return any(
        signal in text
        for signal in temporary_signals
    )


# ============================================================
# CHECK FFMPEG
# ============================================================

def check_ffmpeg() -> bool:
    """
    Check whether FFmpeg is available through PATH.
    """

    try:

        result = subprocess.run(
            [
                "ffmpeg",
                "-version",
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=10,
        )

        if result.returncode == 0:

            first_line = (
                result.stdout.splitlines()[0]
                if result.stdout
                else "FFmpeg detected."
            )

            print(
                f"FFmpeg detected: {first_line}"
            )

            return True

    except Exception as error:

        print(
            "FFmpeg check failed:"
        )

        print(error)

    return False


# ============================================================
# CREATE GEMINI VIDEO PROXY
# ============================================================

def create_gemini_proxy(
    original_video_path: Path,
) -> Tuple[Path, bool]:
    """
    Create a temporary lower-resolution proxy for Gemini.

    The original video is NEVER modified.
    """

    original_video_path = Path(
        original_video_path
    )

    file_size_mb = (
        original_video_path.stat().st_size
        / (1024 * 1024)
    )

    print()
    print("=" * 60)
    print("GEMINI VIDEO OPTIMIZATION")
    print("=" * 60)

    print(
        f"Original size: "
        f"{file_size_mb:.2f} MB"
    )

    # --------------------------------------------------------
    # SMALL VIDEO
    # --------------------------------------------------------

    if file_size_mb < PROXY_THRESHOLD_MB:

        print(
            "Video is below 50 MB."
        )

        print(
            "Using original video for Gemini."
        )

        return (
            original_video_path,
            False,
        )

    # --------------------------------------------------------
    # CHECK FFMPEG
    # --------------------------------------------------------

    if not check_ffmpeg():

        print(
            "FFmpeg is unavailable."
        )

        print(
            "Falling back to original video."
        )

        return (
            original_video_path,
            False,
        )

    # --------------------------------------------------------
    # CREATE TEMPORARY DIRECTORY
    # --------------------------------------------------------

    proxy_directory = (
        Path(tempfile.gettempdir())
        / "skill_exchange_gemini"
    )

    proxy_directory.mkdir(
        parents=True,
        exist_ok=True,
    )

    proxy_path = (
        proxy_directory
        / f"gemini_proxy_{uuid.uuid4().hex}.mp4"
    )

    # --------------------------------------------------------
    # SELECT COMPRESSION PROFILE
    # --------------------------------------------------------

    if file_size_mb < MEDIUM_VIDEO_THRESHOLD_MB:

        scale = "scale=-2:720"

        fps = "30"

        crf = "27"

        audio_bitrate = "112k"

        profile_name = (
            "LIGHT PROXY (720p)"
        )

    elif file_size_mb < LARGE_VIDEO_THRESHOLD_MB:

        scale = "scale=-2:480"

        fps = "24"

        crf = "30"

        audio_bitrate = "96k"

        profile_name = (
            "STANDARD PROXY (480p)"
        )

    else:

        scale = "scale=-2:480"

        fps = "20"

        crf = "32"

        audio_bitrate = "80k"

        profile_name = (
            "STRONG PROXY (480p)"
        )

    print(
        f"Proxy profile: {profile_name}"
    )

    print(
        f"Output file : {proxy_path}"
    )

    # --------------------------------------------------------
    # FFMPEG COMMAND
    # --------------------------------------------------------

    command = [

        "ffmpeg",

        "-y",

        "-i",
        str(original_video_path),

        "-vf",
        scale,

        "-r",
        fps,

        "-c:v",
        "libx264",

        "-preset",
        "veryfast",

        "-crf",
        crf,

        "-pix_fmt",
        "yuv420p",

        "-c:a",
        "aac",

        "-b:a",
        audio_bitrate,

        "-movflags",
        "+faststart",

        str(proxy_path),
    ]

    print()
    print(
        "Creating temporary Gemini proxy..."
    )

    started_at = time.time()

    try:

        process = subprocess.run(
            command,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )

    except Exception as error:

        print()
        print(
            "FFmpeg could not be started."
        )

        print(error)

        print(
            "Falling back to original video."
        )

        return (
            original_video_path,
            False,
        )

    elapsed = (
        time.time()
        - started_at
    )

    # --------------------------------------------------------
    # FFMPEG FAILURE
    # --------------------------------------------------------

    if process.returncode != 0:

        print()
        print(
            "FFmpeg proxy creation failed."
        )

        if process.stderr:

            print(
                process.stderr[-4000:]
            )

        print(
            "Falling back to original video."
        )

        try:

            if proxy_path.exists():

                proxy_path.unlink()

        except Exception:
            pass

        return (
            original_video_path,
            False,
        )

    # --------------------------------------------------------
    # VERIFY PROXY
    # --------------------------------------------------------

    if not proxy_path.exists():

        print(
            "FFmpeg finished but proxy "
            "file was not created."
        )

        print(
            "Falling back to original video."
        )

        return (
            original_video_path,
            False,
        )

    proxy_size_mb = (
        proxy_path.stat().st_size
        / (1024 * 1024)
    )

    reduction = 0

    if file_size_mb > 0:

        reduction = (
            1
            - (
                proxy_size_mb
                / file_size_mb
            )
        ) * 100

    print()
    print(
        f"Proxy created in {elapsed:.1f} seconds."
    )

    print(
        f"Original : "
        f"{file_size_mb:.2f} MB"
    )

    print(
        f"Proxy    : "
        f"{proxy_size_mb:.2f} MB"
    )

    print(
        f"Reduction: "
        f"{reduction:.1f}%"
    )

    print("=" * 60)

    # --------------------------------------------------------
    # SAFETY CHECK
    # --------------------------------------------------------

    if proxy_path.stat().st_size >= (
        original_video_path.stat().st_size
    ):

        print(
            "Proxy is not smaller than the "
            "original."
        )

        print(
            "Using original video instead."
        )

        try:

            proxy_path.unlink()

        except Exception:
            pass

        return (
            original_video_path,
            False,
        )

    return (
        proxy_path,
        True,
    )


# ============================================================
# DELETE LOCAL GEMINI PROXY
# ============================================================

def delete_gemini_proxy(
    proxy_path: Optional[Path],
):

    if proxy_path is None:

        return

    try:

        proxy_path = Path(
            proxy_path
        )

        if proxy_path.exists():

            print()
            print(
                "Deleting temporary Gemini proxy..."
            )

            proxy_path.unlink()

            print(
                "Temporary Gemini proxy deleted."
            )

    except Exception as error:

        print()
        print(
            "Warning: Could not delete "
            "temporary Gemini proxy."
        )

        print(error)


# ============================================================
# UPLOAD VIDEO TO GEMINI
# ============================================================

def upload_video_resumable(
    video_path,
):

    video_path = Path(
        video_path
    )

    if not video_path.exists():

        raise FileNotFoundError(
            f"Video does not exist:\n{video_path}"
        )

    file_size = (
        video_path.stat().st_size
    )

    mime_type = mimetypes.guess_type(
        video_path.name
    )[0]

    if not mime_type:

        mime_type = "video/mp4"

    print()
    print("=" * 60)
    print("UPLOADING VIDEO TO GEMINI")
    print("=" * 60)

    print(
        f"File       : {video_path}"
    )

    print(
        f"Size       : "
        f"{file_size / (1024 * 1024):.2f} MB"
    )

    print(
        f"MIME type  : {mime_type}"
    )

    # --------------------------------------------------------
    # START RESUMABLE UPLOAD
    # --------------------------------------------------------

    start_url = (
        f"{GEMINI_UPLOAD_URL}?key={API_KEY}"
    )

    start_headers = {

        "X-Goog-Upload-Protocol":
            "resumable",

        "X-Goog-Upload-Command":
            "start",

        "X-Goog-Upload-Header-Content-Length":
            str(file_size),

        "X-Goog-Upload-Header-Content-Type":
            mime_type,

        "Content-Type":
            "application/json",
    }

    start_payload = {

        "file": {

            "display_name":
                video_path.name
        }
    }

    response = requests.post(
        start_url,
        headers=start_headers,
        json=start_payload,
        timeout=UPLOAD_TIMEOUT,
    )

    response.raise_for_status()

    upload_url = response.headers.get(
        "X-Goog-Upload-URL"
    )

    if not upload_url:

        raise RuntimeError(
            "Gemini did not return a "
            "resumable upload URL."
        )

    # --------------------------------------------------------
    # UPLOAD CHUNKS
    # --------------------------------------------------------

    offset = 0

    started_at = time.time()

    with open(
        video_path,
        "rb",
    ) as file:

        while offset < file_size:

            chunk = file.read(
                UPLOAD_CHUNK_SIZE
            )

            if not chunk:
                break

            chunk_size = len(
                chunk
            )

            is_final = (
                offset + chunk_size
                >= file_size
            )

            command = (
                "upload, finalize"
                if is_final
                else "upload"
            )

            success = False

            for attempt in range(
                1,
                UPLOAD_MAX_RETRIES + 1,
            ):

                try:

                    upload_headers = {

                        "Content-Length":
                            str(chunk_size),

                        "X-Goog-Upload-Offset":
                            str(offset),

                        "X-Goog-Upload-Command":
                            command,
                    }

                    upload_response = (
                        requests.post(
                            upload_url,
                            headers=upload_headers,
                            data=chunk,
                            timeout=UPLOAD_TIMEOUT,
                        )
                    )

                    upload_response.raise_for_status()

                    success = True

                    break

                except Exception as error:

                    print()
                    print(
                        f"Chunk upload error "
                        f"(attempt "
                        f"{attempt}/"
                        f"{UPLOAD_MAX_RETRIES}):"
                    )

                    print(error)

                    if attempt < UPLOAD_MAX_RETRIES:

                        wait_time = min(
                            5 * attempt,
                            30,
                        )

                        print(
                            f"Retrying chunk in "
                            f"{wait_time} seconds..."
                        )

                        time.sleep(
                            wait_time
                        )

            if not success:

                raise RuntimeError(
                    "Failed to upload a video "
                    "chunk after multiple attempts."
                )

            offset += chunk_size

            elapsed = max(
                time.time() - started_at,
                0.001,
            )

            speed = (
                offset
                / (1024 * 1024)
            ) / elapsed

            percentage = (
                offset
                / file_size
            ) * 100

            print(
                f"\rUploading: "
                f"{percentage:6.2f}% | "
                f"{offset / (1024 * 1024):7.2f} / "
                f"{file_size / (1024 * 1024):.2f} MB | "
                f"{speed:5.2f} MB/s",
                end="",
                flush=True,
            )

    print()

    print(
        f"Upload completed in "
        f"{time.time() - started_at:.1f} seconds."
    )

    # --------------------------------------------------------
    # READ UPLOAD RESPONSE
    # --------------------------------------------------------

    try:

        upload_result = (
            upload_response.json()
        )

    except Exception:

        upload_result = {}

    gemini_file_name = None

    if isinstance(
        upload_result,
        dict,
    ):

        file_data = (
            upload_result.get("file")
        )

        if isinstance(
            file_data,
            dict,
        ):

            gemini_file_name = (
                file_data.get("name")
            )

        if not gemini_file_name:

            gemini_file_name = (
                upload_result.get("name")
            )

    if not gemini_file_name:

        raise RuntimeError(
            "Upload completed, but Gemini "
            "did not return a usable file name."
        )

    print(
        f"Gemini file name: "
        f"{gemini_file_name}"
    )

    # --------------------------------------------------------
    # GET GEMINI FILE
    # --------------------------------------------------------

    gemini_file = client.files.get(
        name=gemini_file_name
    )

    print(
        f"Initial state: "
        f"{gemini_file.state}"
    )

    return gemini_file


# ============================================================
# WAIT FOR GEMINI VIDEO PROCESSING
# ============================================================

def wait_for_video_processing(
    gemini_file,
    timeout_seconds=VIDEO_PROCESSING_TIMEOUT,
):

    print()
    print("=" * 60)
    print("WAITING FOR GEMINI VIDEO PROCESSING")
    print("=" * 60)

    started_at = time.time()

    while True:

        gemini_file = client.files.get(
            name=gemini_file.name
        )

        state = gemini_file.state

        print(
            f"File state: {state}"
        )

        state_name = (
            state.name
            if state is not None
            else ""
        )

        # ----------------------------------------------------
        # READY
        # ----------------------------------------------------

        if state_name == "ACTIVE":

            print(
                "Video processing completed."
            )

            return gemini_file

        # ----------------------------------------------------
        # FAILED
        # ----------------------------------------------------

        if state_name in {
            "FAILED",
            "ERROR",
        }:

            raise RuntimeError(
                f"Gemini video processing failed.\n"
                f"State: {state}"
            )

        # ----------------------------------------------------
        # TIMEOUT
        # ----------------------------------------------------

        elapsed = (
            time.time()
            - started_at
        )

        if elapsed >= timeout_seconds:

            raise TimeoutError(
                "Gemini video processing timed out."
            )

        time.sleep(
            PROCESSING_POLL_INTERVAL
        )


# ============================================================
# ANALYZE VIDEO WITH GEMINI
# ============================================================

def analyze_with_model(
    gemini_file,
    model_name,
):
    """
    Generate the structured validation result synchronously.

    model_name is always the actual model passed to the
    Gemini API. The console therefore reports the same model
    that is actually being called.
    """

    print(
        f"Trying model: {model_name}"
    )

    config = types.GenerateContentConfig(
        response_mime_type="application/json",
        response_schema=SkillValidationResult,
        thinking_config=types.ThinkingConfig(
            thinking_level=GENERATION_THINKING_LEVEL
        ),
        max_output_tokens=1200,
        automatic_function_calling=(
            types.AutomaticFunctionCallingConfig(
                disable=True
            )
        ),
    )

    try:

        return client.models.generate_content(
            model=model_name,
            contents=[
                gemini_file,
                VALIDATION_PROMPT,
            ],
            config=config,
        )

    except Exception as error:

        raise error


# ============================================================
# RUN PRIMARY MODEL
# ============================================================

def run_primary_model(
    gemini_file,
):

    print()
    print("=" * 60)
    print("PRIMARY GEMINI VALIDATION")
    print("=" * 60)

    print(
        f"Primary model: {PRIMARY_MODEL}"
    )

    last_error = None

    for attempt in range(
        1,
        PRIMARY_MODEL_ATTEMPTS + 1,
    ):

        print()

        print(
            f"{PRIMARY_MODEL} generation "
            f"attempt {attempt}/"
            f"{PRIMARY_MODEL_ATTEMPTS}"
        )

        try:

            response = analyze_with_model(
                gemini_file,
                PRIMARY_MODEL,
            )

            print()

            print(
                f"{PRIMARY_MODEL} validation "
                f"succeeded."
            )

            return (
                response,
                PRIMARY_MODEL,
            )

        except Exception as error:

            last_error = error

            print()

            print(
                f"{PRIMARY_MODEL} generation "
                f"error:"
            )

            print(error)

            if not is_temporary_error(
                error
            ):

                raise

            if attempt < PRIMARY_MODEL_ATTEMPTS:

                print()

                print(
                    "Temporary Gemini capacity "
                    "or availability issue."
                )

                print(
                    f"Retrying {PRIMARY_MODEL} "
                    f"in {PRIMARY_MODEL_RETRY_DELAY} "
                    f"seconds..."
                )

                time.sleep(
                    PRIMARY_MODEL_RETRY_DELAY
                )

    raise RuntimeError(
        f"{PRIMARY_MODEL} was temporarily "
        f"unavailable after the primary retry.\n\n"
        f"Last error:\n{last_error}"
    )


# ============================================================
# EMERGENCY FALLBACK MODELS
# ============================================================

def run_fallback_models(
    gemini_file,
):

    print()
    print("=" * 60)
    print("GEMINI EMERGENCY FALLBACK")
    print("=" * 60)

    last_error = None

    for model_name in FALLBACK_MODELS:

        print()

        print(
            f"Fallback model: "
            f"{model_name}"
        )

        for attempt in range(
            1,
            FALLBACK_MODEL_ATTEMPTS + 1,
        ):

            print()

            print(
                f"{model_name} generation "
                f"attempt {attempt}/"
                f"{FALLBACK_MODEL_ATTEMPTS}"
            )

            try:

                response = analyze_with_model(
                    gemini_file,
                    model_name,
                )

                print()

                print(
                    f"{model_name} validation "
                    f"succeeded."
                )

                return (
                    response,
                    model_name,
                )

            except Exception as error:

                last_error = error

                print()

                print(
                    f"{model_name} generation "
                    f"error:"
                )

                print(error)

                # A failed fallback model must not
                # prevent the next fallback model
                # from being attempted.

                print(
                    f"{model_name} fallback attempt "
                    f"failed. Trying the next "
                    f"fallback model if available."
                )

    raise RuntimeError(
        "All Gemini fallback models failed.\n\n"
        f"Last error:\n{last_error}"
    )


# ============================================================
# COMPLETE GEMINI VALIDATION STRATEGY
# ============================================================

def generate_with_model_fallback(
    gemini_file,
):

    print()
    print("=" * 60)
    print("RUNNING GEMINI MULTIMODAL VALIDATION")
    print("=" * 60)

    try:

        return run_primary_model(
            gemini_file
        )

    except Exception as primary_error:

        print()

        print(
            "=" * 60
        )

        print(
            f"Primary model "
            f"{PRIMARY_MODEL} failed."
        )

        print(
            f"Reason: {primary_error}"
        )

        print(
            "=" * 60
        )

        if not is_temporary_error(
            primary_error
        ):

            raise

    return run_fallback_models(
        gemini_file
    )


# ============================================================
# DELETE GEMINI FILE
# ============================================================

def delete_gemini_file(
    gemini_file,
):

    if gemini_file is None:

        return

    try:

        print()

        print(
            "Cleaning up uploaded Gemini file..."
        )

        client.files.delete(
            name=gemini_file.name
        )

        print(
            "Gemini file deleted successfully."
        )

    except Exception as error:

        print(
            "Warning: Could not delete "
            "Gemini file."
        )

        print(error)


# ============================================================
# MAIN VALIDATION FUNCTION
# ============================================================

def validate_video(
    video_path,
    title="",
    description="",
    category="",
):

    video_path = Path(
        video_path
    )

    if not video_path.exists():

        raise FileNotFoundError(
            f"Video not found:\n{video_path}"
        )

    gemini_file = None

    gemini_upload_path = None

    proxy_created = False

    try:

        # ====================================================
        # STEP 1 — CREATE GEMINI PROXY
        # ====================================================

        (
            gemini_upload_path,
            proxy_created,
        ) = create_gemini_proxy(
            video_path
        )

        # ====================================================
        # STEP 2 — UPLOAD VIDEO/PROXY
        # ====================================================

        gemini_file = (
            upload_video_resumable(
                gemini_upload_path
            )
        )

        # ====================================================
        # STEP 3 — WAIT FOR GEMINI PROCESSING
        # ====================================================

        gemini_file = (
            wait_for_video_processing(
                gemini_file
            )
        )

        # ====================================================
        # STEP 4 — MULTIMODAL VALIDATION
        # ====================================================

        response, model_name = (
            generate_with_model_fallback(
                gemini_file
            )
        )

        # ====================================================
        # STEP 5 — PARSE STRUCTURED RESULT
        # ====================================================

        if not response.text:

            raise RuntimeError(
                "Gemini returned an empty response."
            )

        result = (
            SkillValidationResult
            .model_validate_json(
                response.text
            )
        )

        # ====================================================
        # FINAL LOG
        # ====================================================

        print()

        print("=" * 60)
        print("AI VALIDATION COMPLETE")
        print("=" * 60)

        print(
            f"Model used : {model_name}"
        )

        print(
            f"Decision   : "
            f"{result.recommendedDecision}"
        )

        print(
            f"Skill      : "
            f"{result.skill}"
        )

        print(
            f"Category   : "
            f"{result.category}"
        )

        print(
            f"Confidence : "
            f"{result.confidence}"
        )

        print(
            f"Skill video: "
            f"{result.isSkillVideo}"
        )

        print("=" * 60)

        return result

    finally:

        # ====================================================
        # ALWAYS DELETE GEMINI FILE
        # ====================================================

        if gemini_file is not None:

            delete_gemini_file(
                gemini_file
            )

        # ====================================================
        # ALWAYS DELETE LOCAL PROXY
        # ====================================================

        if proxy_created:

            delete_gemini_proxy(
                gemini_upload_path
            )
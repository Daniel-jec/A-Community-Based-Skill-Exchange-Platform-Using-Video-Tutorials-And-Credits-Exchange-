import os
import time
import json
import mimetypes
from pathlib import Path
from typing import List, Optional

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


client = genai.Client(api_key=API_KEY)


# ------------------------------------------------------------
# MODEL FALLBACK ORDER
# ------------------------------------------------------------
#
# 3.8 Flash is the current stable Flash model.
# We keep additional Flash models as fallbacks so a temporary
# capacity problem with one model does not kill the validation.
#
# ------------------------------------------------------------

MODEL_CANDIDATES = [
    "gemini-3.8-flash",
    "gemini-3.7-flash",
    "gemini-3.6-flash",
    "gemini-3.5-flash",
]


# ------------------------------------------------------------
# RESUMABLE UPLOAD SETTINGS
# ------------------------------------------------------------

GEMINI_UPLOAD_URL = (
    "https://generativelanguage.googleapis.com/"
    "upload/v1beta/files"
)

UPLOAD_CHUNK_SIZE = 8 * 1024 * 1024      # 8 MB
UPLOAD_TIMEOUT = 180
UPLOAD_MAX_RETRIES = 5


# ------------------------------------------------------------
# PROCESSING SETTINGS
# ------------------------------------------------------------

VIDEO_PROCESSING_TIMEOUT = 20 * 60      # 20 minutes
PROCESSING_POLL_INTERVAL = 5


# ------------------------------------------------------------
# MODEL REQUEST SETTINGS
# ------------------------------------------------------------

MODEL_ATTEMPTS = 2
MODEL_RETRY_DELAY = 8


# ============================================================
# VALIDATION RESULT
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
# GENERAL SKILL VALIDATION PROMPT
# ============================================================

VALIDATION_PROMPT = r"""
You are the AI validation engine for a general-purpose Skill Exchange
platform.

Your job is NOT to determine whether someone is a professional or expert.

Your job is to determine whether this video represents a genuine,
relevant contribution of a demonstrable skill that another user could
reasonably learn from, practice from, evaluate, or benefit from.

IMPORTANT:

This platform supports essentially ANY demonstrable skill.

Do NOT assume that skills are limited to:
- football
- guitar
- singing
- dancing
- cooking
- drawing
- programming

Those are merely examples.

A valid skill may be completely unknown, uncommon, specialized,
technical, creative, practical, academic, physical, artistic,
professional, hobby-related, or a future skill that was not anticipated
by the platform developers.

============================================================
CORE QUESTION
============================================================

Answer this question:

"Does this video provide genuine, relevant evidence of a demonstrable
skill that another user could reasonably learn from, practice from,
evaluate, or benefit from?"

============================================================
WHAT CAN BE VALID
============================================================

A valid contribution can be:

1. An instructional tutorial.

2. A practical demonstration.

3. A skill walkthrough.

4. A technique demonstration.

5. A genuine skill showcase where the skill itself is clearly being
   demonstrated.

6. A process demonstration.

7. A beginner-level demonstration.

8. An amateur demonstration.

9. A person explaining AND demonstrating a skill.

10. A person demonstrating a skill without much speech.

The video does NOT need to be a formal tutorial.

A beginner does not need to perform perfectly.

Do NOT reject a video merely because the person is inexperienced.

============================================================
IMPORTANT DISTINCTION
============================================================

Separate these concepts:

A. ACTIVITY DETECTED

What is physically or audibly happening?

B. SKILL EVIDENCE

What actual ability or technique is being demonstrated?

C. PLATFORM RELEVANCE

Is this a genuine skill contribution suitable for the Skill Exchange
platform?

These are NOT the same thing.

For example:

A person + football ≠ automatically a valid football skill video.

A person + guitar ≠ automatically a valid guitar skill video.

A person + microphone ≠ automatically a valid singing contribution.

An object being present is NOT sufficient evidence of skill.

============================================================
GENUINE CONTRIBUTION
============================================================

Determine whether the footage appears to be an actual contribution
from the person who is submitting it.

Potentially valid examples:

- A person records themselves demonstrating a football technique.
- A person records themselves playing guitar.
- A person records themselves cooking a dish.
- A person records themselves drawing.
- A person records themselves programming and demonstrating the result.
- A person records themselves repairing something.
- A person records themselves teaching a practical technique.
- A person records themselves demonstrating an uncommon skill.

============================================================
REUSED / ENTERTAINMENT CONTENT
============================================================

Be particularly careful about videos that appear to be reused
entertainment footage rather than an original contribution.

Examples that should normally be rejected:

- Movie clips.
- TV clips.
- Professional sports broadcasts.
- Sports highlight packages.
- Concert recordings.
- Music videos.
- Celebrity performances.
- Professional competition footage.
- Random clips downloaded from social media.
- Fan edits.
- Compilation videos.
- Videos containing unrelated entertainment footage.
- Footage where the submitter appears to be merely showing someone
  else's performance.

Use cautious wording.

Do NOT claim copyright infringement or theft unless the video itself
provides clear evidence.

Instead use descriptions such as:

"appears to be reused entertainment footage"

or

"appears to be a recorded professional performance rather than an
original user demonstration."

============================================================
EXAMPLES
============================================================

Example 1:

A person demonstrates how to curve a football.

VALID.

Even if they are not a professional football player.

Example 2:

A television recording of a professional football match.

INVALID.

The video contains football skill, but it is not a genuine user
contribution.

Example 3:

A person records themselves playing guitar and demonstrates a chord
technique.

VALID.

Example 4:

A professional concert recording of a singer.

INVALID.

The singer clearly demonstrates singing ability, but the submitted
video is reused entertainment/performance footage rather than a
personal skill contribution.

Example 5:

A person records themselves singing a song as their own demonstration.

POTENTIALLY VALID.

Do not reject it merely because it is singing.

Example 6:

A person talks about programming for several minutes but never
demonstrates code, an implementation, a process, or a result.

LIKELY INVALID.

Example 7:

A person demonstrates a programming project and explains how it works.

VALID.

Example 8:

A person is standing beside a guitar but never actually demonstrates
playing.

INVALID.

The presence of the object is not evidence of the skill.

Example 9:

A person demonstrates an unfamiliar technical skill that you did not
expect.

Do NOT reject it merely because the skill is unfamiliar.

Identify the skill as accurately as possible.

============================================================
EVIDENCE REQUIREMENT
============================================================

Do not make the decision from a single object or isolated frame.

Consider the video as a whole.

Look for:

- repeated actions
- technique
- controlled movements
- process progression
- manipulation of tools
- execution of a task
- explanation connected to the demonstration
- visible result
- audio instructions
- consistent behavior
- context
- editing patterns
- signs of professional/reused footage
- whether the submitter appears to be the contributor

============================================================
SKILL QUALITY
============================================================

DO NOT grade professional quality.

Do not reject simply because:

- the person is a beginner
- the technique is imperfect
- the camera quality is poor
- the person makes mistakes
- the result is not professional

The question is whether there is genuine skill evidence.

============================================================
UNKNOWN SKILLS
============================================================

If the skill is unfamiliar:

1. Describe what appears to be happening.
2. Identify the likely skill.
3. Give a suitable category.
4. Explain the evidence.
5. Do not reject merely because the skill is uncommon.

============================================================
CONFIDENCE
============================================================

confidence must be a number from 0.0 to 1.0.

Use higher confidence when the video provides strong and consistent
evidence.

Use lower confidence when:

- the video is ambiguous
- the skill cannot be clearly identified
- the demonstration is incomplete
- the video quality makes analysis difficult
- the source appears suspicious but cannot be established confidently

============================================================
RECOMMENDED DECISION
============================================================

Use exactly one of:

"APPROVE"
"REJECT"
"REVIEW"

Use APPROVE when the video is clearly a genuine skill contribution.

Use REJECT when it clearly fails the platform requirements.

Use REVIEW when the evidence is genuinely ambiguous and human review
would be safer.

============================================================
OUTPUT
============================================================

Return ONLY the requested structured JSON.

Do not include markdown.

Do not invent evidence.

Keep evidence grounded in what is actually visible or audible.
"""


# ============================================================
# HELPERS
# ============================================================

def print_separator():
    print("=" * 60)


def format_mb(value):
    return value / (1024 * 1024)


def is_temporary_error(error):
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
    ]

    return any(signal in text for signal in temporary_signals)


# ============================================================
# RESUMABLE GEMINI UPLOAD
# ============================================================

def upload_video_resumable(video_path):
    """
    Uploads a large video to Gemini using Google's resumable upload
    protocol.

    Returns:
        Gemini File object
    """

    video_path = Path(video_path)

    if not video_path.exists():
        raise FileNotFoundError(
            f"Video does not exist:\n{video_path}"
        )

    file_size = video_path.stat().st_size

    mime_type = mimetypes.guess_type(video_path.name)[0]

    if not mime_type:
        mime_type = "video/mp4"

    print_separator()
    print("UPLOADING VIDEO TO GEMINI")
    print_separator()

    print(f"File       : {video_path}")
    print(f"Size       : {format_mb(file_size):.2f} MB")
    print(f"MIME type  : {mime_type}")
    print()

    print("Starting resumable upload...")

    start_url = f"{GEMINI_UPLOAD_URL}?key={API_KEY}"

    start_headers = {
        "X-Goog-Upload-Protocol": "resumable",
        "X-Goog-Upload-Command": "start",
        "X-Goog-Upload-Header-Content-Length": str(file_size),
        "X-Goog-Upload-Header-Content-Type": mime_type,
        "Content-Type": "application/json",
    }

    start_payload = {
        "file": {
            "display_name": video_path.name
        }
    }

    response = requests.post(
        start_url,
        headers=start_headers,
        json=start_payload,
        timeout=UPLOAD_TIMEOUT,
    )

    response.raise_for_status()

    upload_url = response.headers.get("X-Goog-Upload-URL")

    if not upload_url:
        raise RuntimeError(
            "Gemini did not return a resumable upload URL."
        )

    print("Upload session created successfully.")

    offset = 0
    started_at = time.time()

    with open(video_path, "rb") as file:

        while offset < file_size:

            chunk = file.read(UPLOAD_CHUNK_SIZE)

            if not chunk:
                break

            chunk_size = len(chunk)

            is_final = (
                offset + chunk_size >= file_size
            )

            command = "upload, finalize" if is_final else "upload"

            success = False

            for attempt in range(1, UPLOAD_MAX_RETRIES + 1):

                try:

                    upload_headers = {
                        "Content-Length": str(chunk_size),
                        "X-Goog-Upload-Offset": str(offset),
                        "X-Goog-Upload-Command": command,
                    }

                    upload_response = requests.post(
                        upload_url,
                        headers=upload_headers,
                        data=chunk,
                        timeout=UPLOAD_TIMEOUT,
                    )

                    upload_response.raise_for_status()

                    success = True
                    break

                except Exception as error:

                    print()
                    print(
                        f"Chunk upload error "
                        f"(attempt {attempt}/{UPLOAD_MAX_RETRIES}):"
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

                        time.sleep(wait_time)

            if not success:
                raise RuntimeError(
                    "Failed to upload a video chunk "
                    "after multiple attempts."
                )

            offset += chunk_size

            elapsed = max(
                time.time() - started_at,
                0.001,
            )

            speed = (
                offset / (1024 * 1024)
            ) / elapsed

            percentage = (
                offset / file_size
            ) * 100

            print(
                f"\rUploading: "
                f"{percentage:6.2f}% | "
                f"{format_mb(offset):7.2f} / "
                f"{format_mb(file_size):.2f} MB | "
                f"{speed:5.2f} MB/s",
                end="",
                flush=True,
            )

    print()

    elapsed = time.time() - started_at

    print()
    print(
        f"Upload completed in {elapsed:.1f} seconds."
    )

    # --------------------------------------------------------
    # Extract Gemini file metadata
    # --------------------------------------------------------

    try:
        upload_result = upload_response.json()
    except Exception:
        upload_result = {}

    gemini_file_name = None

    if isinstance(upload_result, dict):

        file_data = upload_result.get("file")

        if isinstance(file_data, dict):
            gemini_file_name = file_data.get("name")

        if not gemini_file_name:
            gemini_file_name = upload_result.get("name")

    if not gemini_file_name:
        raise RuntimeError(
            "Upload completed, but Gemini did not return "
            "a usable file name.\n\n"
            f"Server response:\n{upload_result}"
        )

    print(
        f"Gemini file name: {gemini_file_name}"
    )

    # Retrieve the official SDK File object.
    gemini_file = client.files.get(
        name=gemini_file_name
    )

    print(
        f"Initial state: {gemini_file.state}"
    )

    return gemini_file


# ============================================================
# WAIT FOR GEMINI VIDEO PROCESSING
# ============================================================

def wait_for_video_processing(
    gemini_file,
    timeout_seconds=VIDEO_PROCESSING_TIMEOUT,
):
    """
    Wait until Gemini changes the uploaded video state
    from PROCESSING to ACTIVE.
    """

    print()
    print_separator()
    print("WAITING FOR GEMINI VIDEO PROCESSING")
    print_separator()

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

        if state_name == "ACTIVE":

            print()
            print(
                "Video processing completed."
            )
            print(
                "Video is ready for analysis."
            )

            return gemini_file

        if state_name in {
            "FAILED",
            "ERROR",
        }:

            raise RuntimeError(
                f"Gemini video processing failed.\n"
                f"State: {state}"
            )

        elapsed = time.time() - started_at

        if elapsed >= timeout_seconds:

            raise TimeoutError(
                "Gemini video processing timed out."
            )

        time.sleep(
            PROCESSING_POLL_INTERVAL
        )


# ============================================================
# GEMINI VALIDATION
# ============================================================

def analyze_with_model(
    gemini_file,
    model_name,
):
    """
    Send the already-uploaded Gemini file to one model.

    IMPORTANT:
    The video is NOT uploaded again when switching models.
    """

    print()
    print(
        f"Trying model: {model_name}"
    )

    response = client.models.generate_content(
        model=model_name,
        contents=[
            gemini_file,
            VALIDATION_PROMPT,
        ],
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=SkillValidationResult,
            temperature=0.1,
        ),
    )

    return response


# ============================================================
# ROBUST MODEL FALLBACK
# ============================================================

def generate_with_model_fallback(
    gemini_file,
):
    """
    Try multiple Gemini Flash models.

    A 503 from one model does not cause another 132 MB upload.
    The same Gemini File object is reused.
    """

    print()
    print_separator()
    print("RUNNING GEMINI MULTIMODAL VALIDATION")
    print_separator()

    last_error = None

    for model_index, model_name in enumerate(
        MODEL_CANDIDATES
    ):

        for attempt in range(
            1,
            MODEL_ATTEMPTS + 1,
        ):

            print()
            print(
                f"Model {model_index + 1}/"
                f"{len(MODEL_CANDIDATES)}"
            )

            print(
                f"Generation attempt "
                f"{attempt}/{MODEL_ATTEMPTS}"
            )

            print(
                f"Model: {model_name}"
            )

            try:

                response = analyze_with_model(
                    gemini_file,
                    model_name,
                )

                print()
                print(
                    f"SUCCESS using {model_name}"
                )

                return response, model_name

            except Exception as error:

                last_error = error

                print()
                print(
                    "Gemini generation error:"
                )
                print(error)

                if not is_temporary_error(
                    error
                ):

                    print()
                    print(
                        "This does not look like a "
                        "temporary capacity/rate-limit "
                        "error."
                    )

                    raise

                if attempt < MODEL_ATTEMPTS:

                    wait_time = (
                        MODEL_RETRY_DELAY
                        * attempt
                    )

                    print()
                    print(
                        "Temporary Gemini capacity "
                        "issue."
                    )

                    print(
                        f"Retrying same model in "
                        f"{wait_time} seconds..."
                    )

                    time.sleep(
                        wait_time
                    )

                else:

                    print()
                    print(
                        f"{model_name} did not respond "
                        "successfully."
                    )

                    print(
                        "Moving to next Flash model..."
                    )

    raise RuntimeError(
        "All Gemini model candidates failed.\n\n"
        f"Last error:\n{last_error}"
    )


# ============================================================
# DISPLAY RESULT
# ============================================================

def display_result(
    result,
    model_name,
):

    print()
    print_separator()
    print("VALIDATION RESULT")
    print_separator()

    print()
    print(
        f"Model used: {model_name}"
    )

    print()
    print(
        "Structured result:"
    )

    print(
        json.dumps(
            result.model_dump(),
            indent=2,
            ensure_ascii=False,
        )
    )

    print()

    print_separator()
    print("DECISION SUMMARY")
    print_separator()

    print(
        f"Skill video       : "
        f"{result.isSkillVideo}"
    )

    print(
        f"Skill             : "
        f"{result.skill}"
    )

    print(
        f"Category          : "
        f"{result.category}"
    )

    print(
        f"Confidence        : "
        f"{result.confidence}"
    )

    print(
        f"Genuine contributor: "
        f"{result.genuineUserContribution}"
    )

    print(
        f"Learning value    : "
        f"{result.hasLearningValue}"
    )

    print(
        f"Demonstration type: "
        f"{result.demonstrationType}"
    )

    print(
        f"Decision          : "
        f"{result.recommendedDecision}"
    )

    if result.rejectionReasons:

        print()
        print(
            "Rejection reasons:"
        )

        for reason in result.rejectionReasons:
            print(
                f"  - {reason}"
            )

    print()
    print(
        "Explanation:"
    )

    print(
        result.explanation
    )


# ============================================================
# CLEANUP
# ============================================================

def delete_gemini_file(
    gemini_file,
):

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
# MAIN VALIDATION PIPELINE
# ============================================================

def validate_video(
    video_path,
):

    print()
    print("=" * 60)
    print(
        "SKILL EXCHANGE GENERAL VIDEO VALIDATOR"
    )
    print("=" * 60)

    video_path = Path(video_path)

    if not video_path.exists():

        raise FileNotFoundError(
            f"Video not found:\n{video_path}"
        )

    size_mb = (
        video_path.stat().st_size
        / (1024 * 1024)
    )

    print()
    print(
        f"Test video: {video_path.name}"
    )

    print(
        f"Local size: {size_mb:.2f} MB"
    )

    gemini_file = None

    try:

        # ----------------------------------------------------
        # STEP 1
        # Upload once.
        # ----------------------------------------------------

        gemini_file = upload_video_resumable(
            video_path
        )

        # ----------------------------------------------------
        # STEP 2
        # Wait until ACTIVE.
        # ----------------------------------------------------

        gemini_file = wait_for_video_processing(
            gemini_file
        )

        # ----------------------------------------------------
        # STEP 3
        # Analyze using fallback models.
        # ----------------------------------------------------

        response, model_name = (
            generate_with_model_fallback(
                gemini_file
            )
        )

        # ----------------------------------------------------
        # STEP 4
        # Parse structured output.
        # ----------------------------------------------------

        try:

            result = (
                SkillValidationResult.model_validate_json(
                    response.text
                )
            )

        except Exception as parse_error:

            print()
            print(
                "ERROR: Gemini returned a response "
                "that could not be parsed."
            )

            print()
            print(
                "Raw response:"
            )

            print(
                response.text
            )

            raise parse_error

        # ----------------------------------------------------
        # STEP 5
        # Display result.
        # ----------------------------------------------------

        display_result(
            result,
            model_name,
        )

        return result

    finally:

        # ----------------------------------------------------
        # Always clean up the Gemini File.
        # ----------------------------------------------------

        if gemini_file is not None:

            delete_gemini_file(
                gemini_file
            )


# ============================================================
# TEST VIDEO
# ============================================================
#
# IMPORTANT:
#
# This path is ONLY for this standalone test program.
#
# In the final application, Flutter will upload the video to
# FastAPI and FastAPI will provide the server-side path.
#
# The end user will NEVER type this path.
#
# ============================================================

VIDEO_PATH = (
    r"C:\Users\REJI C JOY\Downloads"
    r"\InShot_20260907_135445268.mp4"
)


# ============================================================
# RUN
# ============================================================

if __name__ == "__main__":

    validate_video(
        r"C:\Users\REJI C JOY\Downloads\InShot_20260907_135445268.mp4"
    )
from pathlib import Path
from uuid import uuid4
import asyncio

import av
import numpy as np
import torch

from fastapi import (
    FastAPI,
    UploadFile,
    File,
    Form,
    HTTPException,
    BackgroundTasks,
)

from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse

from transformers import (
    AutoImageProcessor,
    AutoModelForVideoClassification,
    AutoFeatureExtractor,
    AutoModelForAudioClassification,
)


# ============================================================
# FASTAPI APPLICATION
# ============================================================

app = FastAPI(
    title="Skill Exchange AI Backend",
    version="5.0.0",
)


app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ============================================================
# DIRECTORIES
# ============================================================

BASE_DIR = Path(__file__).resolve().parent

VIDEOS_DIR = BASE_DIR / "videos"
TEMP_DIR = BASE_DIR / "temp"

VIDEOS_DIR.mkdir(
    parents=True,
    exist_ok=True,
)

TEMP_DIR.mkdir(
    parents=True,
    exist_ok=True,
)


# ============================================================
# SUPPORTED VIDEO TYPES
# ============================================================

ALLOWED_VIDEO_EXTENSIONS = {
    ".mp4",
    ".mov",
    ".avi",
}


# ============================================================
# AI MODEL NAMES
# ============================================================

VIDEO_MODEL_NAME = (
    "MCG-NJU/videomae-base-finetuned-kinetics"
)

AUDIO_MODEL_NAME = (
    "MIT/ast-finetuned-audioset-10-10-0.4593"
)


# ============================================================
# GLOBAL MODEL VARIABLES
# ============================================================

video_processor = None
video_model = None

audio_processor = None
audio_model = None


# ============================================================
# LOAD VIDEO AI MODEL
# ============================================================

print()
print("=" * 60)
print("LOADING VIDEO AI MODEL")
print("=" * 60)

print(f"Model: {VIDEO_MODEL_NAME}")
print("This may take some time on first startup...")
print()


try:

    video_processor = (
        AutoImageProcessor.from_pretrained(
            VIDEO_MODEL_NAME
        )
    )

    video_model = (
        AutoModelForVideoClassification.from_pretrained(
            VIDEO_MODEL_NAME
        )
    )

    video_model.eval()

    print()
    print("=" * 60)
    print("VIDEO AI MODEL LOADED")
    print("=" * 60)

except Exception as e:

    print()
    print("=" * 60)
    print("WARNING: VIDEO AI MODEL FAILED TO LOAD")
    print("=" * 60)

    print(f"Error: {e}")

    print()


# ============================================================
# LOAD AUDIO AI MODEL
# ============================================================

print()
print("=" * 60)
print("LOADING AUDIO AI MODEL")
print("=" * 60)

print(f"Model: {AUDIO_MODEL_NAME}")
print("This may take some time on first startup...")
print()


try:

    audio_processor = (
        AutoFeatureExtractor.from_pretrained(
            AUDIO_MODEL_NAME
        )
    )

    audio_model = (
        AutoModelForAudioClassification.from_pretrained(
            AUDIO_MODEL_NAME
        )
    )

    audio_model.eval()

    print()
    print("=" * 60)
    print("AUDIO AI MODEL LOADED")
    print("=" * 60)

except Exception as e:

    print()
    print("=" * 60)
    print("WARNING: AUDIO AI MODEL FAILED TO LOAD")
    print("=" * 60)

    print(f"Error: {e}")

    print()


# ============================================================
# VISUAL SKILL MAPPING
# ============================================================

SKILL_MAPPING = {

    # --------------------------------------------------------
    # MUSIC
    # --------------------------------------------------------
    "singing": {
        "category": "Music",
        "skill": "Singing",
    },
    "playing guitar": {
        "category": "Music",
        "skill": "Guitar",
    },
    "playing piano": {
        "category": "Music",
        "skill": "Piano",
    },
    "playing violin": {
        "category": "Music",
        "skill": "Violin",
    },
    "playing drums": {
        "category": "Music",
        "skill": "Drums",
    },
    "playing keyboard": {
        "category": "Music",
        "skill": "Keyboard",
    },

    # --------------------------------------------------------
    # COOKING
    # --------------------------------------------------------
    "cooking": {
        "category": "Cooking",
        "skill": "Cooking",
    },
    "making a cake": {
        "category": "Cooking",
        "skill": "Baking",
    },
    "making pizza": {
        "category": "Cooking",
        "skill": "Pizza Making",
    },
    "cutting vegetables": {
        "category": "Cooking",
        "skill": "Cooking",
    },
    "preparing food": {
        "category": "Cooking",
        "skill": "Food Preparation",
    },

    # --------------------------------------------------------
    # ART
    # --------------------------------------------------------
    "drawing": {
        "category": "Art",
        "skill": "Drawing",
    },
    "painting": {
        "category": "Art",
        "skill": "Painting",
    },
    "spray painting": {
        "category": "Art",
        "skill": "Painting",
    },
    "carving": {
        "category": "Art",
        "skill": "Carving",
    },

    # --------------------------------------------------------
    # DANCE / PERFORMANCE
    # --------------------------------------------------------
    "dancing": {
        "category": "Dance",
        "skill": "Dancing",
    },
    "breakdancing": {
        "category": "Dance",
        "skill": "Breakdancing",
    },
    "dancing gangnam style": {
        "category": "Dance",
        "skill": "Dancing",
    },
    "dancing macarena": {
        "category": "Dance",
        "skill": "Dancing",
    },

    # --------------------------------------------------------
    # SPORTS
    # --------------------------------------------------------
    "playing basketball": {
        "category": "Sports",
        "skill": "Basketball",
    },
    "playing football": {
        "category": "Sports",
        "skill": "Football",
    },
    "playing tennis": {
        "category": "Sports",
        "skill": "Tennis",
    },
    "playing badminton": {
        "category": "Sports",
        "skill": "Badminton",
    },
    "playing volleyball": {
        "category": "Sports",
        "skill": "Volleyball",
    },
    "playing soccer": {
        "category": "Sports",
        "skill": "Football",
    },
    "swimming": {
        "category": "Sports",
        "skill": "Swimming",
    },
    "diving": {
        "category": "Sports",
        "skill": "Diving",
    },

    # --------------------------------------------------------
    # FITNESS / MARTIAL ARTS
    # --------------------------------------------------------
    "yoga": {
        "category": "Fitness",
        "skill": "Yoga",
    },
    "stretching": {
        "category": "Fitness",
        "skill": "Stretching",
    },
    "weightlifting": {
        "category": "Fitness",
        "skill": "Weightlifting",
    },
    "exercising": {
        "category": "Fitness",
        "skill": "Exercise",
    },
    "martial arts": {
        "category": "Martial Arts",
        "skill": "Martial Arts",
    },
    "karate": {
        "category": "Martial Arts",
        "skill": "Karate",
    },

    # --------------------------------------------------------
    # PRACTICAL / VEHICLE SKILLS
    # --------------------------------------------------------
    "driving": {
        "category": "Practical Skills",
        "skill": "Driving",
    },
    "riding": {
        "category": "Practical Skills",
        "skill": "Riding",
    },
    "cycling": {
        "category": "Practical Skills",
        "skill": "Cycling",
    },

    # --------------------------------------------------------
    # CRAFT / DIY
    # --------------------------------------------------------
    "woodworking": {
        "category": "DIY & Crafts",
        "skill": "Woodworking",
    },
    "making jewelry": {
        "category": "DIY & Crafts",
        "skill": "Jewelry Making",
    },
    "sewing": {
        "category": "DIY & Crafts",
        "skill": "Sewing",
    },
    "knitting": {
        "category": "DIY & Crafts",
        "skill": "Knitting",
    },
    "crafting": {
        "category": "DIY & Crafts",
        "skill": "Crafting",
    },

    # --------------------------------------------------------
    # PERSONAL SKILLS
    # --------------------------------------------------------
    "applying makeup": {
        "category": "Personal Skills",
        "skill": "Makeup",
    },
    "hair styling": {
        "category": "Personal Skills",
        "skill": "Hair Styling",
    },
}


# ============================================================
# AUDIO SKILL MAPPING
# ============================================================

AUDIO_SKILL_MAPPING = {

    "singing": {
        "category": "Music",
        "skill": "Singing",
        "primary": True,
    },

    # Generic audio labels are useful supporting evidence,
    # but must not independently prove a skill.
    "music": {
        "category": "Music",
        "skill": "Music",
        "primary": False,
    },

    "musical instrument": {
        "category": "Music",
        "skill": "Musical Instrument",
        "primary": True,
    },

    "guitar": {
        "category": "Music",
        "skill": "Guitar",
        "primary": True,
    },

    "piano": {
        "category": "Music",
        "skill": "Piano",
        "primary": True,
    },

    "keyboard": {
        "category": "Music",
        "skill": "Keyboard",
        "primary": True,
    },

    "drum": {
        "category": "Music",
        "skill": "Drums",
        "primary": True,
    },

    "violin": {
        "category": "Music",
        "skill": "Violin",
        "primary": True,
    },

    "speech": {
        "category": "Communication",
        "skill": "Public Speaking",
        "primary": False,
    },
}


# ============================================================
# EXTRACT VIDEO FRAMES
# ============================================================

def extract_video_frames(
    video_path,
    num_frames=16,
):

    container = av.open(
        str(video_path)
    )

    frames = []

    try:

        video_stream = (
            container.streams.video[0]
        )

        total_frames = (
            video_stream.frames
        )

        # ----------------------------------------------------
        # FALLBACK IF FRAME COUNT IS UNKNOWN
        # ----------------------------------------------------

        if (
            total_frames is None
            or total_frames <= 0
        ):

            decoded_frames = []

            for frame in container.decode(
                video=0
            ):

                decoded_frames.append(
                    frame.to_rgb().to_ndarray()
                )

            if not decoded_frames:
                return []

            indices = np.linspace(
                0,
                len(decoded_frames) - 1,
                min(
                    num_frames,
                    len(decoded_frames),
                ),
            ).astype(int)

            return [
                decoded_frames[index]
                for index in indices
            ]

        # ----------------------------------------------------
        # EVENLY SAMPLE FRAMES
        # ----------------------------------------------------

        indices = np.linspace(
            0,
            total_frames - 1,
            min(
                num_frames,
                total_frames,
            ),
        ).astype(int)

        index_set = set(
            indices.tolist()
        )

        for index, frame in enumerate(
            container.decode(video=0)
        ):

            if index in index_set:

                frames.append(
                    frame.to_rgb().to_ndarray()
                )

            if len(frames) >= num_frames:
                break

    finally:

        container.close()

    return frames


# ============================================================
# EXTRACT AUDIO
# ============================================================

def extract_audio(
    video_path,
    target_sample_rate=16000,
):

    container = av.open(
        str(video_path)
    )

    try:

        if not container.streams.audio:

            return None

        resampler = av.audio.resampler.AudioResampler(
            format="fltp",
            layout="mono",
            rate=target_sample_rate,
        )

        chunks = []

        for frame in container.decode(
            audio=0
        ):

            resampled_frames = (
                resampler.resample(frame)
            )

            if not isinstance(
                resampled_frames,
                list,
            ):

                resampled_frames = [
                    resampled_frames
                ]

            for resampled in resampled_frames:

                array = (
                    resampled.to_ndarray()
                )

                if array.ndim > 1:

                    array = array[0]

                chunks.append(array)

        if not chunks:

            return None

        audio = np.concatenate(
            chunks
        ).astype(
            np.float32
        )

        return audio

    finally:

        container.close()


# ============================================================
# VISUAL AI ANALYSIS
# ============================================================

def analyze_video(
    video_path
):

    print()
    print("=" * 60)
    print("VISUAL AI ANALYSIS")
    print("=" * 60)

    if (
        video_model is None
        or video_processor is None
    ):
        print("Visual AI model is unavailable.")
        return {
            "confidence": 0.0,
            "action": None,
            "category": None,
            "skill": None,
            "evidenceScore": 0.0,
            "candidates": [],
        }

    frames = extract_video_frames(
        video_path,
        num_frames=16,
    )

    print(f"Extracted {len(frames)} frames.")

    if not frames:
        print("No video frames found.")
        return {
            "confidence": 0.0,
            "action": None,
            "category": None,
            "skill": None,
            "evidenceScore": 0.0,
            "candidates": [],
        }

    print("Running VideoMAE inference...")

    inputs = video_processor(
        frames,
        return_tensors="pt",
    )

    with torch.no_grad():
        outputs = video_model(**inputs)

    probabilities = torch.softmax(
        outputs.logits,
        dim=-1,
    )

    top_k = min(5, probabilities.shape[-1])
    values, indices = torch.topk(
        probabilities,
        k=top_k,
    )

    print()
    print("VISUAL AI PREDICTIONS")
    print("-" * 60)

    candidates = []

    for value, index in zip(values[0], indices[0]):
        label = video_model.config.id2label[index.item()]
        confidence = float(value.item())
        normalized_label = label.lower().strip()

        mapped_category = None
        mapped_skill = None
        matched_mapping = None

        # Prefer the longest matching mapping so that specific labels
        # such as "dancing gangnam style" are resolved before a shorter
        # generic mapping such as "dancing".
        matching_mappings = [
            (mapped_label, info)
            for mapped_label, info in SKILL_MAPPING.items()
            if mapped_label in normalized_label
        ]

        if matching_mappings:
            matched_mapping, info = max(
                matching_mappings,
                key=lambda item: len(item[0]),
            )
            mapped_category = info["category"]
            mapped_skill = info["skill"]

        candidate = {
            "label": normalized_label,
            "confidence": confidence,
            "category": mapped_category,
            "skill": mapped_skill,
            "matchedMapping": matched_mapping,
        }

        candidates.append(candidate)
        print(f"{label}: {confidence:.4f}")

    mapped_candidates = [
        candidate
        for candidate in candidates
        if candidate["skill"] is not None
    ]

    if not mapped_candidates:
        best_raw = candidates[0] if candidates else None
        return {
            "confidence": best_raw["confidence"] if best_raw else 0.0,
            "action": best_raw["label"] if best_raw else None,
            "category": None,
            "skill": None,
            "evidenceScore": 0.0,
            "candidates": candidates,
        }

    # --------------------------------------------------------
    # GENERAL-PURPOSE VISUAL EVIDENCE SCORE
    # --------------------------------------------------------
    # Several related predictions are useful evidence even when the
    # single top label is not highly confident. This is important for
    # open-ended skill videos because VideoMAE may choose an unusual
    # but semantically related Kinetics label (for example
    # "robot dancing" for a human dancing video).
    #
    # We only combine predictions that resolve to the SAME skill.
    # This prevents unrelated classes such as drawing + dancing from
    # being added together.
    skill_groups = {}

    for candidate in mapped_candidates:
        key = (candidate["category"], candidate["skill"])
        skill_groups.setdefault(key, []).append(candidate)

    grouped = []

    for key, group in skill_groups.items():
        group = sorted(
            group,
            key=lambda item: item["confidence"],
            reverse=True,
        )

        strongest = group[0]["confidence"]
        supporting = sum(
            item["confidence"]
            for item in group[1:]
        )

        # Supporting predictions count, but less than the strongest
        # prediction. The score is capped at 1.0.
        evidence_score = min(
            1.0,
            strongest + (0.35 * supporting),
        )

        grouped.append({
            "category": key[0],
            "skill": key[1],
            "strongestConfidence": strongest,
            "supportingConfidence": supporting,
            "evidenceScore": evidence_score,
            "candidates": group,
        })

    best_group = max(
        grouped,
        key=lambda item: item["evidenceScore"],
    )

    best_candidate = max(
        best_group["candidates"],
        key=lambda item: item["confidence"],
    )

    return {
        "confidence": best_candidate["confidence"],
        "action": best_candidate["label"],
        "category": best_group["category"],
        "skill": best_group["skill"],
        "evidenceScore": best_group["evidenceScore"],
        "strongestConfidence": best_group["strongestConfidence"],
        "supportingConfidence": best_group["supportingConfidence"],
        "candidates": candidates,
    }


# ============================================================
# AUDIO AI ANALYSIS
# ============================================================

def analyze_audio(
    video_path
):

    print()
    print("=" * 60)
    print("AUDIO AI ANALYSIS")
    print("=" * 60)

    if (
        audio_model is None
        or audio_processor is None
    ):
        print("Audio AI model is unavailable.")
        return {
            "confidence": 0.0,
            "label": None,
            "category": None,
            "skill": None,
            "primary": False,
            "candidates": [],
        }

    audio = extract_audio(
        video_path,
        target_sample_rate=16000,
    )

    if audio is None:
        print("No audio track found.")
        return {
            "confidence": 0.0,
            "label": None,
            "category": None,
            "skill": None,
            "primary": False,
            "candidates": [],
        }

    print(f"Audio samples extracted: {len(audio)}")

    max_samples = 30 * 16000
    if len(audio) > max_samples:
        audio = audio[:max_samples]

    print("Running AST audio inference...")

    inputs = audio_processor(
        audio,
        sampling_rate=16000,
        return_tensors="pt",
    )

    with torch.no_grad():
        outputs = audio_model(**inputs)

    probabilities = torch.sigmoid(outputs.logits)
    top_k = min(10, probabilities.shape[-1])
    values, indices = torch.topk(
        probabilities,
        k=top_k,
    )

    print()
    print("AUDIO AI PREDICTIONS")
    print("-" * 60)

    candidates = []

    for value, index in zip(values[0], indices[0]):
        label = audio_model.config.id2label[index.item()]
        confidence = float(value.item())
        normalized_label = label.lower().strip()

        mapped_category = None
        mapped_skill = None
        primary = False
        matched_mapping = None

        matching_mappings = [
            (mapped_label, info)
            for mapped_label, info in AUDIO_SKILL_MAPPING.items()
            if mapped_label in normalized_label
        ]

        if matching_mappings:
            matched_mapping, info = max(
                matching_mappings,
                key=lambda item: len(item[0]),
            )
            mapped_category = info["category"]
            mapped_skill = info["skill"]
            primary = info.get("primary", False)

        candidate = {
            "label": normalized_label,
            "confidence": confidence,
            "category": mapped_category,
            "skill": mapped_skill,
            "primary": primary,
            "matchedMapping": matched_mapping,
        }

        candidates.append(candidate)
        print(f"{label}: {confidence:.4f}")

    # --------------------------------------------------------
    # IMPORTANT AUDIO RULE
    # --------------------------------------------------------
    # Never replace a strong generic audio result (Music) with a
    # much weaker specific label (Singing). The strongest primary
    # label is used only when one is actually present. Otherwise
    # the strongest generic/supporting label is returned as context.
    # --------------------------------------------------------

    primary_candidates = [
        candidate
        for candidate in candidates
        if (
            candidate["primary"]
            and candidate["confidence"] >= 0.20
        )
    ]

    if primary_candidates:
        best_candidate = max(
            primary_candidates,
            key=lambda item: item["confidence"],
        )
    else:
        mapped_candidates = [
            candidate
            for candidate in candidates
            if candidate["skill"] is not None
        ]

        best_candidate = (
            max(
                mapped_candidates,
                key=lambda item: item["confidence"],
            )
            if mapped_candidates
            else None
        )

    if best_candidate:
        return {
            "confidence": best_candidate["confidence"],
            "label": best_candidate["label"],
            "category": best_candidate["category"],
            "skill": best_candidate["skill"],
            "primary": best_candidate["primary"],
            "candidates": candidates,
        }

    best_raw = candidates[0] if candidates else None

    return {
        "confidence": best_raw["confidence"] if best_raw else 0.0,
        "label": best_raw["label"] if best_raw else None,
        "category": None,
        "skill": None,
        "primary": False,
        "candidates": candidates,
    }


# ============================================================
# MULTIMODAL AI VALIDATION
# ============================================================

def validate_video_with_ai(
    video_path
):

    print()
    print("=" * 60)
    print("GENERAL-PURPOSE MULTIMODAL AI VALIDATION V5")
    print("=" * 60)
    print(f"Video: {video_path}")

    visual_result = analyze_video(video_path)
    audio_result = analyze_audio(video_path)

    visual_confidence = float(
        visual_result.get("confidence", 0.0)
    )
    visual_evidence_score = float(
        visual_result.get("evidenceScore", 0.0)
    )
    audio_confidence = float(
        audio_result.get("confidence", 0.0)
    )

    visual_skill = visual_result.get("skill")
    visual_category = visual_result.get("category")
    visual_action = visual_result.get("action")

    audio_skill = audio_result.get("skill")
    audio_category = audio_result.get("category")
    audio_label = audio_result.get("label")
    audio_primary = bool(audio_result.get("primary", False))

    is_skill_video = False
    final_category = None
    final_skill = None
    validation_confidence = 0.0
    evidence_type = "none"
    validation_reason = (
        "Insufficient evidence of a demonstrable skill."
    )

    # ========================================================
    # RULE 1 — STRONG VISUAL EVIDENCE
    # ========================================================
    # The evidence score can be higher than the top-1 model score
    # when multiple top predictions agree on the same skill.
    # This is more robust than a single hard top-1 threshold.

    if (
        visual_skill is not None
        and visual_evidence_score >= 0.52
    ):
        is_skill_video = True
        final_category = visual_category
        final_skill = visual_skill
        validation_confidence = visual_evidence_score
        evidence_type = "visual_consensus"
        validation_reason = (
            "Multiple related visual predictions provide sufficient "
            "evidence of a demonstrable skill."
        )

    # ========================================================
    # RULE 2 — VERY STRONG PRIMARY AUDIO EVIDENCE
    # ========================================================
    # Audio can validate skills such as singing or instruments only
    # when AST gives a genuinely specific primary label. Generic
    # Music is NOT enough.

    elif (
        audio_primary
        and audio_skill is not None
        and audio_confidence >= 0.70
    ):
        is_skill_video = True
        final_category = audio_category
        final_skill = audio_skill
        validation_confidence = audio_confidence
        evidence_type = "primary_audio"
        validation_reason = (
            "Strong specific audio evidence supports the detected skill."
        )

    # ========================================================
    # RULE 3 — VISUAL + GENERIC AUDIO SUPPORT
    # ========================================================
    # Music/song can support an activity such as dancing, but it does
    # not prove a skill by itself.

    elif (
        visual_skill is not None
        and visual_evidence_score >= 0.42
        and audio_label in (
            "music",
            "song",
            "singing",
        )
        and audio_confidence >= 0.50
    ):
        combined_confidence = min(
            1.0,
            (visual_evidence_score * 0.75)
            + (audio_confidence * 0.25),
        )

        if combined_confidence >= 0.50:
            is_skill_video = True
            final_category = visual_category
            final_skill = visual_skill
            validation_confidence = combined_confidence
            evidence_type = "visual+audio_support"
            validation_reason = (
                "Visual skill evidence is supported by relevant "
                "audio context."
            )
        else:
            validation_confidence = combined_confidence
            final_category = visual_category
            final_skill = visual_skill
            evidence_type = "insufficient_combined"
            validation_reason = (
                "Related visual and audio evidence was detected, "
                "but it is not strong enough for approval."
            )

    # ========================================================
    # RULE 4 — STRONG SPECIFIC AUDIO + MODERATE VISUAL SUPPORT
    # ========================================================
    elif (
        audio_primary
        and audio_skill is not None
        and audio_confidence >= 0.55
        and visual_skill is not None
        and visual_evidence_score >= 0.25
    ):
        combined_confidence = min(
            1.0,
            (audio_confidence * 0.65)
            + (visual_evidence_score * 0.35),
        )

        if combined_confidence >= 0.50:
            is_skill_video = True
            final_category = audio_category
            final_skill = audio_skill
            validation_confidence = combined_confidence
            evidence_type = "audio+visual_support"
            validation_reason = (
                "Specific audio skill evidence is supported by "
                "visual evidence."
            )
        else:
            validation_confidence = combined_confidence
            final_category = audio_category
            final_skill = audio_skill
            evidence_type = "insufficient_combined"
            validation_reason = (
                "Specific audio evidence was detected, but the "
                "combined evidence is not strong enough for approval."
            )

    # ========================================================
    # RULE 5 — MODERATE VISUAL EVIDENCE
    # ========================================================
    else:
        validation_confidence = max(
            visual_evidence_score,
            visual_confidence,
            audio_confidence if audio_primary else 0.0,
        )

        final_category = visual_category
        final_skill = visual_skill

        if visual_skill is not None:
            evidence_type = "weak_visual"
            validation_reason = (
                "A possible skill was detected, but the available "
                "evidence is not strong enough for approval."
            )
        elif audio_label == "music":
            evidence_type = "generic_audio"
            validation_reason = (
                "Music was detected, but generic music alone does "
                "not establish a demonstrable skill."
            )
        else:
            evidence_type = "none"
            validation_reason = (
                "No sufficiently strong evidence of a demonstrable skill."
            )

    status = "approved" if is_skill_video else "rejected"

    result = {
        "isSkillVideo": is_skill_video,
        "confidence": round(validation_confidence, 4),
        "validationConfidence": round(validation_confidence, 4),
        "category": final_category,
        "skill": final_skill,
        "detectedAction": visual_action,
        "audioLabel": audio_label,
        "audioConfidence": round(audio_confidence, 4),
        "audioPrimary": audio_primary,
        "visualConfidence": round(visual_confidence, 4),
        "visualEvidenceScore": round(visual_evidence_score, 4),
        "evidenceType": evidence_type,
        "validationReason": validation_reason,
        "status": status,
        "visualCandidates": visual_result.get("candidates", []),
        "audioCandidates": audio_result.get("candidates", []),
    }

    print()
    print("=" * 60)
    print("FINAL AI VALIDATION RESULT V5")
    print("=" * 60)
    print(f"Skill Video         : {result['isSkillVideo']}")
    print(f"Validation Conf.    : {result['validationConfidence']}")
    print(f"Category            : {result['category']}")
    print(f"Skill               : {result['skill']}")
    print(f"Visual              : {result['detectedAction']}")
    print(f"Visual Confidence   : {result['visualConfidence']}")
    print(f"Visual Evidence    : {result['visualEvidenceScore']}")
    print(f"Audio               : {result['audioLabel']}")
    print(f"Audio Confidence    : {result['audioConfidence']}")
    print(f"Audio Primary       : {result['audioPrimary']}")
    print(f"Evidence Type       : {result['evidenceType']}")
    print(f"Reason              : {result['validationReason']}")
    print(f"Status              : {result['status']}")
    print("=" * 60)

    return result


# ============================================================
# BACKGROUND VIDEO PROCESSING
# ============================================================

async def process_video(
    video_id,
    video_path,
):

    print()
    print("=" * 60)
    print("BACKGROUND VIDEO PROCESSING")
    print("=" * 60)

    print(
        f"Video ID: {video_id}"
    )

    try:

        result = await asyncio.to_thread(
            validate_video_with_ai,
            video_path,
        )

        print()
        print("=" * 60)
        print("VIDEO PROCESSING FINISHED")
        print("=" * 60)

        print(
            f"Video ID: {video_id}"
        )

        print(
            f"Result: {result}"
        )

        # Firestore update will be
        # connected after the AI test
        # is confirmed.

    except Exception as e:

        print()
        print("=" * 60)
        print("VIDEO PROCESSING ERROR")
        print("=" * 60)

        print(
            f"Video ID: {video_id}"
        )

        print(
            f"Error: {e}"
        )


# ============================================================
# UPLOAD VIDEO
# ============================================================

@app.post("/upload-video")
async def upload_video(

    background_tasks: BackgroundTasks,

    user_id: str = Form(...),

    video_id: str = Form(...),

    title: str = Form(...),

    description: str = Form(""),

    category: str = Form(""),

    video: UploadFile = File(...),

):

    # --------------------------------------------------------
    # BASIC VALIDATION
    # --------------------------------------------------------

    if not user_id.strip():

        raise HTTPException(
            status_code=400,
            detail="User ID is required.",
        )

    if not video_id.strip():

        raise HTTPException(
            status_code=400,
            detail="Video ID is required.",
        )

    if not title.strip():

        raise HTTPException(
            status_code=400,
            detail="Video title is required.",
        )

    # --------------------------------------------------------
    # ORIGINAL FILE
    # --------------------------------------------------------

    original_filename = (
        video.filename
        or "uploaded_video.mp4"
    )

    extension = Path(
        original_filename
    ).suffix.lower()

    if extension not in (
        ALLOWED_VIDEO_EXTENSIONS
    ):

        raise HTTPException(
            status_code=400,
            detail=(
                "Only MP4, MOV and AVI "
                "videos are supported."
            ),
        )

    # --------------------------------------------------------
    # SAFE USER ID
    # --------------------------------------------------------

    safe_user_id = "".join(
        character
        for character in user_id
        if (
            character.isalnum()
            or character in (
                "-",
                "_",
            )
        )
    )

    if not safe_user_id:

        safe_user_id = "unknown_user"

    user_directory = (
        VIDEOS_DIR /
        safe_user_id
    )

    user_directory.mkdir(
        parents=True,
        exist_ok=True,
    )

    # --------------------------------------------------------
    # UNIQUE FILE NAME
    # --------------------------------------------------------

    stored_filename = (
        f"{uuid4().hex}"
        f"{extension}"
    )

    video_path = (
        user_directory /
        stored_filename
    )

    # --------------------------------------------------------
    # SAVE VIDEO
    # --------------------------------------------------------

    file_size = 0

    try:

        with open(
            video_path,
            "wb",
        ) as output_file:

            while True:

                chunk = await video.read(
                    1024 * 1024
                )

                if not chunk:

                    break

                output_file.write(
                    chunk
                )

                file_size += len(chunk)

    except Exception as e:

        if video_path.exists():

            video_path.unlink()

        raise HTTPException(
            status_code=500,
            detail=(
                f"Failed to save video: {e}"
            ),
        )

    finally:

        await video.close()

    # --------------------------------------------------------
    # PRINT UPLOAD INFORMATION
    # --------------------------------------------------------

    print()
    print("=" * 60)
    print("VIDEO UPLOAD SUCCESS")
    print("=" * 60)

    print(
        f"Video ID      : {video_id}"
    )

    print(
        f"User ID       : {user_id}"
    )

    print(
        f"Title         : {title}"
    )

    print(
        f"Category      : {category}"
    )

    print(
        f"Original File : {original_filename}"
    )

    print(
        f"Stored File   : {stored_filename}"
    )

    print(
        f"File Size     : {file_size} bytes"
    )

    print(
        f"Video Path    : {video_path}"
    )

    print(
        "Status        : processing"
    )

    print(
        "AI            : STARTED"
    )

    print("=" * 60)

    # --------------------------------------------------------
    # START BACKGROUND AI
    # --------------------------------------------------------

    background_tasks.add_task(
        process_video,
        video_id,
        video_path,
    )

    # --------------------------------------------------------
    # RETURN RESPONSE
    # --------------------------------------------------------

    return {

        "success":
            True,

        "videoId":
            video_id,

        "userId":
            user_id,

        "title":
            title,

        "description":
            description,

        "category":
            category,

        "originalFileName":
            original_filename,

        "storedFileName":
            stored_filename,

        "storagePath":
            str(video_path),

        "fileSize":
            file_size,

        "status":
            "processing",

        "progress":
            100,
    }


# ============================================================
# SERVE STORED VIDEO
# ============================================================

@app.get(
    "/videos/{user_id}/{filename}"
)
async def get_video(
    user_id: str,
    filename: str,
):

    video_path = (
        VIDEOS_DIR /
        user_id /
        filename
    )

    if not video_path.exists():

        raise HTTPException(
            status_code=404,
            detail="Video not found.",
        )

    media_types = {

        ".mp4":
            "video/mp4",

        ".mov":
            "video/quicktime",

        ".avi":
            "video/x-msvideo",
    }

    media_type = media_types.get(
        video_path.suffix.lower(),
        "application/octet-stream",
    )

    return FileResponse(
        path=video_path,
        media_type=media_type,
        filename=video_path.name,
    )


# ============================================================
# ROOT ENDPOINT
# ============================================================

@app.get("/")
async def root():

    return {

        "message":
            "Skill Exchange AI Backend",

        "version":
            "3.0.0",

        "status":
            "running",
    }
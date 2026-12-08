import asyncio
import hashlib
from pathlib import Path
from uuid import uuid4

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

from google.cloud import firestore
from google.cloud.firestore_v1.base_query import FieldFilter

from firebase import db
from gemini_validator import validate_video
from credit_service import reward_approved_video, purchase_video
from notification_service import create_notification


# ============================================================
# FASTAPI APPLICATION
# ============================================================

app = FastAPI(
    title="Skill Exchange Backend",
    version="1.0.0",
)


# ============================================================
# CORS
# ============================================================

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
# TEMPORARY PROCESSING STATUS
# ============================================================

video_status = {}


# ============================================================
# FIRESTORE COLLECTIONS
# ============================================================

VIDEO_COLLECTION = "videoUploads"

# This collection permanently records which exact video
# contents have already been accepted as Skill Exchange
# contributions.
#
# Document ID = SHA-256 content hash
#
# Example:
#
# approvedVideoContent/
#     8fbcd0efb928675784e572b140bf7b451452de42db4f113000ad7f3a4952a02c
#
APPROVED_CONTENT_COLLECTION = "approvedVideoContent"


# ============================================================
# SAFE USER ID
# ============================================================

def sanitize_user_id(user_id: str):

    safe_user_id = "".join(
        character
        for character in user_id
        if (
            character.isalnum()
            or character in ("-", "_")
        )
    )

    if not safe_user_id:
        safe_user_id = "unknown_user"

    return safe_user_id


# ============================================================
# FIRESTORE HELPER
# ============================================================

def save_video_to_firestore(
    video_id: str,
    data: dict,
):
    """
    Create or update videoUploads/{video_id}.

    Flutter already creates this document before uploading
    the actual video, so the backend updates that same
    document using merge=True.
    """

    db.collection(
        VIDEO_COLLECTION
    ).document(
        video_id
    ).set(
        data,
        merge=True,
    )


# ============================================================
# FIRESTORE SERVER TIMESTAMP
# ============================================================

def firestore_server_timestamp():

    from google.cloud.firestore_v1 import SERVER_TIMESTAMP

    return SERVER_TIMESTAMP


# ============================================================
# FIND PREVIOUSLY APPROVED CONTENT
# ============================================================

def find_approved_duplicate(
    content_hash: str,
    current_video_id: str,
):
    """
    Check whether the exact same video content has already
    been approved as a Skill Exchange contribution.

    The check is based on SHA-256 contentHash.

    Therefore:

        Same video + different videoId = duplicate
        Same video + different user   = duplicate

    The current video's own document is ignored.
    """

    if not content_hash:
        return None

    try:

        documents = (
            db.collection(
                VIDEO_COLLECTION
            )
            .where(
                filter=FieldFilter(
                    "contentHash",
                    "==",
                    content_hash,
                )
            )
            .stream()
        )

        for document in documents:

            # Ignore the current upload.
            if document.id == current_video_id:
                continue

            data = document.to_dict() or {}

            # Only an already APPROVED contribution counts
            # as an existing contribution.
            if data.get("status") != "approved":
                continue

            return {
                "videoId": document.id,

                "userId":
                    data.get(
                        "userId"
                    ),

                "contentHash":
                    data.get(
                        "contentHash"
                    ),

                "title":
                    data.get(
                        "title"
                    ),

                "detectedSkill":
                    data.get(
                        "detectedSkill"
                    ),

                "detectedCategory":
                    data.get(
                        "detectedCategory"
                    ),
            }

    except Exception as error:

        print()
        print("=" * 60)
        print("DUPLICATE CONTENT CHECK ERROR")
        print("=" * 60)

        print(
            f"Error: {error}"
        )

        print("=" * 60)

        # Do not automatically reject the upload merely
        # because the duplicate lookup itself failed.
        return None

    return None


# ============================================================
# ATOMIC CONTENT CLAIM
# ============================================================

def claim_approved_content(
    content_hash: str,
    video_id: str,
    user_id: str,
    title: str,
    skill: str,
    category: str,
):
    """
    Atomically claim a video content hash.

    This protects against a race condition where two users
    upload the exact same video at almost the same time.

    Example:

        User A -> Gemini APPROVE
        User B -> Gemini APPROVE

    Both may pass the normal duplicate lookup before either
    Firestore document is updated.

    This transaction ensures that only ONE of them can claim
    the content hash.

    Returns:

        {
            "claimed": True,
            ...
        }

    OR:

        {
            "claimed": False,
            ...
        }
    """

    if not content_hash:

        return {
            "claimed": False,
            "reason": "Content hash is missing.",
        }

    content_ref = (
        db.collection(
            APPROVED_CONTENT_COLLECTION
        )
        .document(
            content_hash
        )
    )

    transaction = db.transaction()

    @firestore.transactional
    def perform_claim(transaction):

        snapshot = next(
            transaction.get(
                content_ref
            )
        )

        # ----------------------------------------------------
        # CONTENT ALREADY CLAIMED
        # ----------------------------------------------------

        if snapshot.exists:

            existing_data = (
                snapshot.to_dict()
                or {}
            )

            return {
                "claimed": False,

                "reason": (
                    "Same video content "
                    "has already been "
                    "accepted as a "
                    "Skill Exchange "
                    "contribution."
                ),

                "existingVideoId":
                    existing_data.get(
                        "videoId"
                    ),

                "existingUserId":
                    existing_data.get(
                        "userId"
                    ),
            }

        # ----------------------------------------------------
        # CLAIM CONTENT
        # ----------------------------------------------------

        transaction.set(
            content_ref,
            {
                "contentHash":
                    content_hash,

                "videoId":
                    video_id,

                "userId":
                    user_id,

                "title":
                    title,

                "detectedSkill":
                    skill,

                "detectedCategory":
                    category,

                "status":
                    "approved",

                "createdAt":
                    firestore_server_timestamp(),
            },
        )

        return {
            "claimed": True,

            "reason":
                "Video content claimed successfully.",
        }

    return perform_claim(transaction)


# ============================================================
# DUPLICATE REJECTION RESULT
# ============================================================

def build_duplicate_result(
    content_hash: str,
    duplicate: dict,
):
    """
    Build a consistent AI/result object for a duplicate
    contribution.
    """

    return {
        "isSkillVideo": False,

        "confidence": 1.0,

        "skill":
            duplicate.get(
                "detectedSkill"
            ),

        "category":
            duplicate.get(
                "detectedCategory"
            ),

        "genuineUserContribution":
            False,

        "hasLearningValue":
            False,

        "demonstrationType":
            "duplicate_content",

        "recommendedDecision":
            "REJECT",

        "rejectionReasons": [
            (
                "Exact same video content "
                "has already been contributed "
                "to the Skill Exchange platform."
            )
        ],

        "explanation": (
            "This exact video file has already "
            "been accepted as a Skill Exchange "
            "contribution. Re-uploading the same "
            "content does not create a new "
            "contribution."
        ),

        "duplicateContent":
            True,

        "contentHash":
            content_hash,

        "duplicateOfVideoId":
            duplicate.get(
                "videoId"
            ),

        "duplicateOfUserId":
            duplicate.get(
                "userId"
            ),
    }


# ============================================================
# SAVE DUPLICATE REJECTION
# ============================================================

def reject_duplicate_video(
    video_id: str,
    user_id: str,
    content_hash: str,
    duplicate: dict,
):
    """
    Mark a video as rejected because the exact same content
    was already contributed.
    """

    duplicate_result = build_duplicate_result(
        content_hash,
        duplicate,
    )

    reward_result = {
        "rewarded": False,
        "amount": 0,
        "reason": (
            "Duplicate video content"
        ),
    }

    # --------------------------------------------------------
    # LOCAL STATUS
    # --------------------------------------------------------

    video_status[video_id] = {
        **video_status.get(
            video_id,
            {}
        ),

        "status":
            "rejected",

        "progress":
            100,

        "contentHash":
            content_hash,

        "isSkillVideo":
            False,

        "duplicateContent":
            True,

        "duplicateOfVideoId":
            duplicate.get(
                "videoId"
            ),

        "duplicateOfUserId":
            duplicate.get(
                "userId"
            ),

        "aiResult":
            duplicate_result,

        "creditReward":
            reward_result,
    }

    # --------------------------------------------------------
    # FIRESTORE
    # --------------------------------------------------------

    save_video_to_firestore(
        video_id,
        {
            "status":
                "rejected",

            "progress":
                100,

            "contentHash":
                content_hash,

            "isSkillVideo":
                False,

            "duplicateContent":
                True,

            "duplicateOfVideoId":
                duplicate.get(
                    "videoId"
                ),

            "duplicateOfUserId":
                duplicate.get(
                    "userId"
                ),

            "aiResult":
                duplicate_result,

            "creditReward":
                reward_result,

            "rejectionReason": (
                "Exact same video content "
                "has already been contributed."
            ),

            "processedAt":
                firestore_server_timestamp(),
        },
    )

    # --------------------------------------------------------
    # NOTIFICATION
    # --------------------------------------------------------

    try:
        create_notification(
            user_id=user_id,
            notification_type="video_duplicate",
            title="Video already contributed",
            message=(
                f'Your video "{video_id}" was not accepted because '
                "the exact same video content has already been "
                "contributed. No credits were awarded."
            ),
            video_id=video_id,
            credits=0,
        )
    except Exception as notification_error:
        print(
            f"Notification creation failed: {notification_error}"
        )

    # --------------------------------------------------------
    # CONSOLE
    # --------------------------------------------------------

    print()
    print("=" * 60)
    print("DUPLICATE CONTRIBUTION DETECTED")
    print("=" * 60)

    print(
        f"Current Video ID : {video_id}"
    )

    print(
        f"Current User ID  : {user_id}"
    )

    print(
        f"Content Hash     : {content_hash}"
    )

    print(
        f"Original Video ID: "
        f"{duplicate.get('videoId')}"
    )

    print(
        f"Original User ID : "
        f"{duplicate.get('userId')}"
    )

    print(
        f"Original Skill   : "
        f"{duplicate.get('detectedSkill')}"
    )

    print(
        "Decision         : REJECT"
    )

    print(
        "Reason           : "
        "Exact video content already contributed"
    )

    print("=" * 60)

    return duplicate_result, reward_result


# ============================================================
# BACKGROUND GEMINI VALIDATION
# ============================================================

async def process_video(
    video_id: str,
    video_path: Path,
    user_id: str,
    title: str,
    description: str,
    category: str,
    content_hash: str,
):
    """
    Run video validation in the background.

    Validation flow:

        1. Check exact duplicate content.
        2. If duplicate exists, reject immediately.
        3. Otherwise run Gemini.
        4. If Gemini rejects, no reward.
        5. If Gemini approves, atomically claim content.
        6. If content claim succeeds, reward user.
        7. If another upload claimed it first, reject.
    """

    print()
    print("=" * 60)
    print("BACKGROUND VIDEO PROCESSING")
    print("=" * 60)

    print(
        f"Video ID : {video_id}"
    )

    print(
        f"Video    : {video_path}"
    )

    print(
        f"Content Hash : {content_hash}"
    )

    # ========================================================
    # UPDATE LOCAL STATUS
    # ========================================================

    video_status[video_id] = {
        **video_status.get(
            video_id,
            {}
        ),

        "status":
            "analyzing",

        "progress":
            50,

        "contentHash":
            content_hash,
    }

    # ========================================================
    # UPDATE FIRESTORE
    # ========================================================

    try:

        save_video_to_firestore(
            video_id,
            {
                "status":
                    "analyzing",

                "progress":
                    50,

                "contentHash":
                    content_hash,

                "aiStartedAt":
                    firestore_server_timestamp(),
            },
        )

    except Exception as error:

        print(
            f"Firestore status update failed: {error}"
        )

    try:

        # ====================================================
        # DUPLICATE CONTENT CHECK
        # ====================================================

        print()
        print(
            "Checking for previously approved "
            "video content..."
        )

        duplicate = await asyncio.to_thread(
            find_approved_duplicate,
            content_hash,
            video_id,
        )

        if duplicate:

            reject_duplicate_video(
                video_id,
                user_id,
                content_hash,
                duplicate,
            )

            print()
            print("=" * 60)
            print("DUPLICATE VIDEO REJECTED")
            print("=" * 60)

            print(
                "Gemini validation skipped."
            )

            print(
                "Credit reward : 0"
            )

            print("=" * 60)

            return

        # ====================================================
        # GEMINI VALIDATION
        # ====================================================

        print()
        print(
            "No previously approved duplicate found."
        )

        print(
            "Starting Gemini validation..."
        )

        result = await asyncio.to_thread(
            validate_video,
            video_path,
            title,
            description,
            category,
        )

        # ====================================================
        # CONVERT RESULT
        # ====================================================

        if hasattr(
            result,
            "model_dump",
        ):

            result_data = result.model_dump()

        elif isinstance(
            result,
            dict,
        ):

            result_data = result

        else:

            result_data = {
                "result":
                    str(result)
            }

        # ====================================================
        # DECISION
        # ====================================================

        decision = result_data.get(
            "recommendedDecision"
        )

        if decision == "APPROVE":

            final_status = "approved"

        elif decision == "REJECT":

            final_status = "rejected"

        else:

            final_status = "review"

        # ====================================================
        # EXTRACT IMPORTANT AI FIELDS
        # ====================================================

        is_skill_video = result_data.get(
            "isSkillVideo"
        )

        ai_confidence = result_data.get(
            "confidence"
        )

        detected_skill = result_data.get(
            "skill"
        )

        detected_category = result_data.get(
            "category"
        )

        # ====================================================
        # CREDIT REWARD
        # ====================================================

        reward_result = None

        # ----------------------------------------------------
        # ONLY APPROVED VIDEOS CAN REACH THIS SECTION
        # ----------------------------------------------------

        if final_status == "approved":

            # =================================================
            # ATOMIC CONTENT CLAIM
            # =================================================

            print()
            print(
                "Claiming approved video content..."
            )

            claim_result = await asyncio.to_thread(
                claim_approved_content,
                content_hash,
                video_id,
                user_id,
                title,
                detected_skill,
                detected_category,
            )

            # -------------------------------------------------
            # CONTENT ALREADY CLAIMED
            # -------------------------------------------------

            if not claim_result.get(
                "claimed",
                False,
            ):

                print()
                print(
                    "CONTENT CLAIM FAILED"
                )

                print(
                    "Reason:"
                )

                print(
                    claim_result.get(
                        "reason"
                    )
                )

                duplicate_result = {
                    **result_data,

                    "isSkillVideo":
                        False,

                    "genuineUserContribution":
                        False,

                    "duplicateContent":
                        True,

                    "recommendedDecision":
                        "REJECT",

                    "rejectionReasons": [
                        (
                            "The exact same video "
                            "content was already "
                            "accepted as a "
                            "Skill Exchange "
                            "contribution."
                        )
                    ],

                    "duplicateOfVideoId":
                        claim_result.get(
                            "existingVideoId"
                        ),

                    "duplicateOfUserId":
                        claim_result.get(
                            "existingUserId"
                        ),
                }

                reward_result = {
                    "rewarded":
                        False,

                    "amount":
                        0,

                    "reason":
                        "Duplicate video content",
                }

                # ---------------------------------------------
                # LOCAL STATUS
                # ---------------------------------------------

                video_status[video_id] = {

                    **video_status.get(
                        video_id,
                        {}
                    ),

                    "status":
                        "rejected",

                    "progress":
                        100,

                    "contentHash":
                        content_hash,

                    "isSkillVideo":
                        False,

                    "aiConfidence":
                        ai_confidence,

                    "detectedSkill":
                        detected_skill,

                    "detectedCategory":
                        detected_category,

                    "duplicateContent":
                        True,

                    "duplicateOfVideoId":
                        claim_result.get(
                            "existingVideoId"
                        ),

                    "duplicateOfUserId":
                        claim_result.get(
                            "existingUserId"
                        ),

                    "aiResult":
                        duplicate_result,

                    "creditReward":
                        reward_result,
                }

                # ---------------------------------------------
                # FIRESTORE
                # ---------------------------------------------

                save_video_to_firestore(
                    video_id,
                    {
                        "status":
                            "rejected",

                        "progress":
                            100,

                        "contentHash":
                            content_hash,

                        "isSkillVideo":
                            False,

                        "aiConfidence":
                            ai_confidence,

                        "detectedSkill":
                            detected_skill,

                        "detectedCategory":
                            detected_category,

                        "duplicateContent":
                            True,

                        "duplicateOfVideoId":
                            claim_result.get(
                                "existingVideoId"
                            ),

                        "duplicateOfUserId":
                            claim_result.get(
                                "existingUserId"
                            ),

                        "aiResult":
                            duplicate_result,

                        "creditReward":
                            reward_result,

                        "rejectionReason": (
                            "Exact same video "
                            "content has already "
                            "been contributed."
                        ),

                        "processedAt":
                            firestore_server_timestamp(),
                    },
                )

                print()
                print("=" * 60)
                print("DUPLICATE VIDEO REJECTED")
                print("=" * 60)

                print(
                    f"Video ID : {video_id}"
                )

                print(
                    "AI decision was APPROVE, "
                    "but contribution was rejected "
                    "because the content was already "
                    "claimed."
                )

                print(
                    "Credit reward : 0"
                )

                print("=" * 60)

                return

            # =================================================
            # CONTENT CLAIMED SUCCESSFULLY
            # =================================================

            print(
                "Content claim successful."
            )

            # =================================================
            # CREDIT REWARD
            # =================================================

            try:

                reward_result = await asyncio.to_thread(
                    reward_approved_video,
                    user_id,
                    video_id,
                    content_hash,
                )

                print()
                print(
                    "CREDIT REWARD"
                )

                print(
                    "-" * 60
                )

                print(
                    f"Rewarded : "
                    f"{reward_result.get('rewarded')}"
                )

                print(
                    f"Amount   : "
                    f"{reward_result.get('amount', 0)}"
                )

                print(
                    f"Reason   : "
                    f"{reward_result.get('reason')}"
                )

                print(
                    "-" * 60
                )

            except Exception as reward_error:

                print()
                print(
                    "CREDIT REWARD ERROR"
                )

                print(
                    "-" * 60
                )

                print(
                    f"Error: {reward_error}"
                )

                print(
                    "-" * 60
                )

                reward_result = {
                    "rewarded":
                        False,

                    "amount":
                        0,

                    "error":
                        str(reward_error),
                }

        # ====================================================
        # UPDATE LOCAL STATUS
        # ====================================================

        video_status[video_id] = {

            **video_status.get(
                video_id,
                {}
            ),

            "status":
                final_status,

            "progress":
                100,

            "contentHash":
                content_hash,

            "isSkillVideo":
                is_skill_video,

            "aiConfidence":
                ai_confidence,

            "detectedSkill":
                detected_skill,

            "detectedCategory":
                detected_category,

            "aiResult":
                result_data,

            "creditReward":
                reward_result,
        }

        # ====================================================
        # UPDATE FIRESTORE
        # ====================================================

        save_video_to_firestore(
            video_id,
            {
                "status":
                    final_status,

                "progress":
                    100,

                "contentHash":
                    content_hash,

                "isSkillVideo":
                    is_skill_video,

                "aiConfidence":
                    ai_confidence,

                "detectedSkill":
                    detected_skill,

                "detectedCategory":
                    detected_category,

                "aiResult":
                    result_data,

                "creditReward":
                    reward_result,

                "processedAt":
                    firestore_server_timestamp(),
            },
        )

        # ====================================================
        # CREATE USER NOTIFICATION
        # ====================================================

        try:
            if final_status == "approved":
                reward_amount = 0
                if isinstance(reward_result, dict):
                    reward_amount = int(
                        reward_result.get("amount", 0) or 0
                    )

                if reward_amount > 0:
                    notification_title = "Skill video approved 🎉"
                    notification_message = (
                        f'Your video "{title}" was approved as a '
                        f"valid Skill Exchange contribution. "
                        f"You earned {reward_amount} credits."
                    )
                else:
                    notification_title = "Skill video approved"
                    notification_message = (
                        f'Your video "{title}" was approved as a '
                        "valid Skill Exchange contribution."
                    )

                create_notification(
                    user_id=user_id,
                    notification_type="video_approved",
                    title=notification_title,
                    message=notification_message,
                    video_id=video_id,
                    credits=reward_amount,
                )

            elif final_status == "rejected":
                reasons = result_data.get("rejectionReasons") or []
                reason = (
                    str(reasons[0])
                    if isinstance(reasons, list) and reasons
                    else str(
                        result_data.get(
                            "explanation",
                            "The video was not accepted as a valid Skill Exchange contribution.",
                        )
                    )
                )

                create_notification(
                    user_id=user_id,
                    notification_type="video_rejected",
                    title="Skill video rejected",
                    message=(
                        f'Your video "{title}" was not accepted. '
                        f"Reason: {reason}"
                    ),
                    video_id=video_id,
                    credits=0,
                )

            else:
                create_notification(
                    user_id=user_id,
                    notification_type="video_review",
                    title="Skill video under review",
                    message=(
                        f'Your video "{title}" requires additional '
                        "review before it can be approved."
                    ),
                    video_id=video_id,
                    credits=0,
                )

        except Exception as notification_error:
            print()
            print("NOTIFICATION CREATION ERROR")
            print("-" * 60)
            print(f"Error: {notification_error}")
            print("-" * 60)

        # ====================================================
        # CONSOLE OUTPUT
        # ====================================================

        print()
        print("=" * 60)
        print("AI VALIDATION COMPLETE")
        print("=" * 60)

        print(
            f"Video ID   : {video_id}"
        )

        print(
            f"Decision   : {decision}"
        )

        print(
            f"Skill      : {detected_skill}"
        )

        print(
            f"Category   : {detected_category}"
        )

        print(
            f"Confidence : {ai_confidence}"
        )

        print(
            f"Content Hash : {content_hash}"
        )

        print(
            "Firestore  : UPDATED"
        )

        print("=" * 60)

    except Exception as error:

        # ====================================================
        # ERROR HANDLING
        # ====================================================

        print()
        print("=" * 60)
        print("VIDEO PROCESSING ERROR")
        print("=" * 60)

        print(
            f"Video ID : {video_id}"
        )

        print(
            f"Error    : {error}"
        )

        video_status[video_id] = {

            **video_status.get(
                video_id,
                {}
            ),

            "status":
                "error",

            "progress":
                100,

            "contentHash":
                content_hash,

            "error":
                str(error),
        }

        # ====================================================
        # FIRESTORE ERROR STATUS
        # ====================================================

        try:

            save_video_to_firestore(
                video_id,
                {
                    "status":
                        "error",

                    "progress":
                        100,

                    "contentHash":
                        content_hash,

                    "error":
                        str(error),

                    "processedAt":
                        firestore_server_timestamp(),
                },
            )

            print(
                "Firestore: ERROR STATUS SAVED"
            )

        except Exception as firestore_error:

            print(
                "Firestore error update failed:"
            )

            print(
                firestore_error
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

    # ========================================================
    # BASIC VALIDATION
    # ========================================================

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

    # ========================================================
    # ORIGINAL FILE
    # ========================================================

    original_filename = (
        video.filename
        or "uploaded_video.mp4"
    )

    extension = Path(
        original_filename
    ).suffix.lower()

    if extension not in ALLOWED_VIDEO_EXTENSIONS:

        raise HTTPException(
            status_code=400,
            detail=(
                "Only MP4, MOV and AVI "
                "videos are supported."
            ),
        )

    # ========================================================
    # USER DIRECTORY
    # ========================================================

    safe_user_id = sanitize_user_id(
        user_id
    )

    user_directory = (
        VIDEOS_DIR /
        safe_user_id
    )

    user_directory.mkdir(
        parents=True,
        exist_ok=True,
    )

    # ========================================================
    # UNIQUE STORED FILE NAME
    # ========================================================

    stored_filename = (
        f"{uuid4().hex}"
        f"{extension}"
    )

    video_path = (
        user_directory /
        stored_filename
    )

    # ========================================================
    # INITIAL LOCAL STATUS
    # ========================================================

    video_status[video_id] = {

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

        "status":
            "uploading",

        "progress":
            0,
    }

    # ========================================================
    # SAVE VIDEO LOCALLY + CALCULATE SHA-256
    # ========================================================

    file_size = 0

    sha256 = hashlib.sha256()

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

                # Calculate SHA-256 from exactly the bytes
                # that were written to disk.
                sha256.update(
                    chunk
                )

                file_size += len(
                    chunk
                )

    except Exception as error:

        if video_path.exists():

            video_path.unlink()

        video_status.pop(
            video_id,
            None,
        )

        raise HTTPException(
            status_code=500,
            detail=(
                f"Failed to save video: "
                f"{error}"
            ),
        )

    finally:

        await video.close()

    # ========================================================
    # FINAL CONTENT HASH
    # ========================================================

    content_hash = sha256.hexdigest()

    # ========================================================
    # UPDATE LOCAL STATUS
    # ========================================================

    video_status[video_id] = {

        **video_status[video_id],

        "status":
            "processing",

        "progress":
            100,

        "fileSize":
            file_size,

        "contentHash":
            content_hash,
    }

    # ========================================================
    # WRITE UPLOAD INFORMATION TO FIRESTORE
    # ========================================================

    try:

        save_video_to_firestore(
            video_id,
            {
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

                "contentHash":
                    content_hash,

                "status":
                    "processing",

                "progress":
                    100,

                "uploadedAt":
                    firestore_server_timestamp(),
            },
        )

        print(
            "Firestore upload record: UPDATED"
        )

    except Exception as error:

        print()
        print(
            "WARNING: Firestore upload update failed."
        )

        print(
            f"Error: {error}"
        )

    # ========================================================
    # CONSOLE
    # ========================================================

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
        f"Content Hash  : {content_hash}"
    )

    print(
        f"Video Path    : {video_path}"
    )

    print(
        "Status        : processing"
    )

    print(
        "AI            : Gemini"
    )

    print(
        "Firestore     : UPDATED"
    )

    print("=" * 60)

    # ========================================================
    # START BACKGROUND VALIDATION
    # ========================================================

    background_tasks.add_task(

        process_video,

        video_id,

        video_path,

        user_id,

        title,

        description,

        category,

        content_hash,

    )

    # ========================================================
    # RESPONSE TO FLUTTER
    # ========================================================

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

        "contentHash":
            content_hash,

        "status":
            "processing",

        "progress":
            100,
    }


# ============================================================
# PURCHASE VIDEO
# ============================================================

@app.post("/purchase-video")
async def purchase_video_endpoint(
    buyer_user_id: str = Form(...),
    video_id: str = Form(...),
):
    """Purchase access to an approved Skill Exchange video."""

    if not buyer_user_id.strip():
        raise HTTPException(
            status_code=400,
            detail="Buyer user ID is required.",
        )

    if not video_id.strip():
        raise HTTPException(
            status_code=400,
            detail="Video ID is required.",
        )

    try:
        purchase_result = await asyncio.to_thread(
            purchase_video,
            buyer_user_id.strip(),
            video_id.strip(),
        )

        if not purchase_result.get("success", False):
            if purchase_result.get("alreadyPurchased"):
                return purchase_result

            raise HTTPException(
                status_code=400,
                detail=purchase_result.get(
                    "reason",
                    "Unable to purchase video.",
                ),
            )

        return purchase_result

    except HTTPException:
        raise

    except Exception as error:
        print()
        print("=" * 60)
        print("VIDEO PURCHASE ERROR")
        print("=" * 60)
        print(f"Buyer User ID : {buyer_user_id}")
        print(f"Video ID      : {video_id}")
        print(f"Error         : {error}")
        print("=" * 60)

        raise HTTPException(
            status_code=500,
            detail="Failed to purchase video.",
        )


# ============================================================
# VIDEO STATUS
# ============================================================

@app.get(
    "/video-status/{video_id}"
)
async def get_video_status(
    video_id: str,
):

    result = video_status.get(
        video_id
    )

    if result is None:

        # ----------------------------------------------------
        # Try Firestore
        # ----------------------------------------------------

        document = (
            db.collection(
                VIDEO_COLLECTION
            )
            .document(
                video_id
            )
            .get()
        )

        if document.exists:

            return document.to_dict()

        raise HTTPException(
            status_code=404,
            detail="Video ID not found.",
        )

    return result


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

    safe_user_id = sanitize_user_id(
        user_id
    )

    video_path = (
        VIDEOS_DIR /
        safe_user_id /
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
# ROOT
# ============================================================

@app.get("/")
async def root():

    return {

        "message":
            "Skill Exchange Backend",

        "version":
            "1.0.0",

        "status":
            "running",
    }


# ============================================================
# START SERVER
# ============================================================

if __name__ == "__main__":
    import uvicorn

    uvicorn.run(
        app,
        host="0.0.0.0",
        port=8000,
        access_log=False,
    )
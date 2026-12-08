from datetime import datetime, timezone
from uuid import uuid4

from firebase import db


NOTIFICATION_COLLECTION = "notifications"


def create_notification(
    user_id: str,
    notification_type: str,
    title: str,
    message: str,
    video_id: str | None = None,
    credits: int = 0,
) -> dict:
    """
    Create a notification for one Skill Exchange user.

    This function is deliberately kept separate from the
    video/credit business logic so notification failures never
    cancel an already completed credit reward or video decision.
    """

    if not user_id:
        raise ValueError("user_id is required")

    notification_id = uuid4().hex

    notification_data = {
        "notificationId": notification_id,
        "userId": user_id,
        "type": notification_type,
        "title": title,
        "message": message,
        "videoId": video_id,
        "credits": int(credits or 0),
        "isRead": False,
        "createdAt": datetime.now(timezone.utc),
    }

    db.collection(
        NOTIFICATION_COLLECTION
    ).document(
        notification_id
    ).set(
        notification_data
    )

    print()
    print("=" * 60)
    print("NOTIFICATION CREATED")
    print("=" * 60)
    print(f"User ID : {user_id}")
    print(f"Type    : {notification_type}")
    print(f"Title   : {title}")
    print(f"Credits : {credits}")
    print(f"Video ID: {video_id}")
    print("=" * 60)

    return notification_data

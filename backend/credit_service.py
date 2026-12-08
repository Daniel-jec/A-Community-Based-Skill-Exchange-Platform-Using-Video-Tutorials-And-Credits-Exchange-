from datetime import datetime, timezone

from firebase import db
from google.cloud import firestore


REWARD_AMOUNT = 10
VIDEO_PRICE = 5

TRANSACTION_COLLECTION = "creditTransactions"
USER_COLLECTION = "users"
VIDEO_COLLECTION = "videoUploads"
PURCHASE_COLLECTION = "videoPurchases"


def reward_approved_video(
    user_id: str,
    video_id: str,
    content_hash: str,
) -> dict:
    """
    Award 10 credits for an approved skill video.

    Duplicate protection is based on user_id + content_hash.
    """

    reward_key = f"{user_id}_{content_hash}"

    transaction_ref = (
        db.collection(TRANSACTION_COLLECTION)
        .document(reward_key)
    )

    user_ref = (
        db.collection(USER_COLLECTION)
        .document(user_id)
    )

    transaction = db.transaction()

    @firestore.transactional
    def apply_reward(transaction):
        transaction_snapshot = next(
            transaction.get(transaction_ref)
        )

        if transaction_snapshot.exists:
            return {
                "rewarded": False,
                "amount": 0,
                "reason": "Same video content already rewarded",
            }

        user_snapshot = next(
            transaction.get(user_ref)
        )

        if not user_snapshot.exists:
            raise ValueError(
                f"User document not found for user_id={user_id}"
            )

        user_data = user_snapshot.to_dict() or {}
        current_credits = user_data.get("credits", 0)

        try:
            current_credits = int(current_credits)
        except (TypeError, ValueError):
            current_credits = 0

        new_credits = current_credits + REWARD_AMOUNT

        transaction.update(
            user_ref,
            {"credits": new_credits},
        )

        transaction.set(
            transaction_ref,
            {
                "userId": user_id,
                "videoId": video_id,
                "contentHash": content_hash,
                "type": "earned",
                "amount": REWARD_AMOUNT,
                "reason": "Approved skill video",
                "createdAt": datetime.now(timezone.utc),
            },
        )

        return {
            "rewarded": True,
            "amount": REWARD_AMOUNT,
            "previousCredits": current_credits,
            "newCredits": new_credits,
            "reason": "Approved skill video",
        }

    return apply_reward(transaction)


def purchase_video(
    buyer_user_id: str,
    video_id: str,
) -> dict:
    """
    Purchase an approved video for 5 credits.

    The entire exchange is atomic:
    buyer -5, creator +5, purchase record created,
    and both ledger entries created in the same transaction.
    """

    if not buyer_user_id:
        raise ValueError("Buyer user ID is required.")

    if not video_id:
        raise ValueError("Video ID is required.")

    video_ref = (
        db.collection(VIDEO_COLLECTION)
        .document(video_id)
    )

    buyer_ref = (
        db.collection(USER_COLLECTION)
        .document(buyer_user_id)
    )

    purchase_key = f"{buyer_user_id}_{video_id}"

    purchase_ref = (
        db.collection(PURCHASE_COLLECTION)
        .document(purchase_key)
    )

    transaction = db.transaction()

    @firestore.transactional
    def apply_purchase(transaction):
        video_snapshot = next(
            transaction.get(video_ref)
        )
        buyer_snapshot = next(
            transaction.get(buyer_ref)
        )
        purchase_snapshot = next(
            transaction.get(purchase_ref)
        )

        if purchase_snapshot.exists:
            purchase_data = purchase_snapshot.to_dict() or {}
            return {
                "success": True,
                "alreadyPurchased": True,
                "videoId": video_id,
                "creatorUserId": purchase_data.get("creatorUserId"),
                "buyerUserId": buyer_user_id,
                "amount": 0,
                "reason": "Video already purchased.",
            }

        if not video_snapshot.exists:
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": "Video not found.",
            }

        if not buyer_snapshot.exists:
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": "Buyer user document not found.",
            }

        video_data = video_snapshot.to_dict() or {}
        buyer_data = buyer_snapshot.to_dict() or {}

        if video_data.get("status") != "approved":
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": "Only approved skill videos can be purchased.",
            }

        creator_user_id = str(video_data.get("userId") or "")

        if not creator_user_id:
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": "Video creator information is missing.",
            }

        if creator_user_id == buyer_user_id:
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": "You cannot purchase your own video.",
            }

        creator_ref = (
            db.collection(USER_COLLECTION)
            .document(creator_user_id)
        )

        creator_snapshot = next(
            transaction.get(creator_ref)
        )

        if not creator_snapshot.exists:
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": "Video creator user document not found.",
            }

        creator_data = creator_snapshot.to_dict() or {}

        buyer_credits = buyer_data.get("credits", 0)
        try:
            buyer_credits = int(buyer_credits)
        except (TypeError, ValueError):
            buyer_credits = 0

        if buyer_credits < VIDEO_PRICE:
            return {
                "success": False,
                "alreadyPurchased": False,
                "reason": (
                    f"Insufficient credits. "
                    f"You need {VIDEO_PRICE} credits."
                ),
                "requiredCredits": VIDEO_PRICE,
                "currentCredits": buyer_credits,
            }

        creator_credits = creator_data.get("credits", 0)
        try:
            creator_credits = int(creator_credits)
        except (TypeError, ValueError):
            creator_credits = 0

        new_buyer_credits = buyer_credits - VIDEO_PRICE
        new_creator_credits = creator_credits + VIDEO_PRICE
        now = datetime.now(timezone.utc)

        buyer_ledger_ref = (
            db.collection(TRANSACTION_COLLECTION)
            .document(f"spent_{purchase_key}")
        )

        creator_ledger_ref = (
            db.collection(TRANSACTION_COLLECTION)
            .document(f"earned_{purchase_key}")
        )

        transaction.update(
            buyer_ref,
            {"credits": new_buyer_credits},
        )

        transaction.update(
            creator_ref,
            {"credits": new_creator_credits},
        )

        transaction.set(
            purchase_ref,
            {
                "purchaseId": purchase_key,
                "userId": buyer_user_id,
                "buyerUserId": buyer_user_id,
                "videoId": video_id,
                "creatorUserId": creator_user_id,
                "creditsSpent": VIDEO_PRICE,
                "createdAt": now,
                "purchasedAt": now,
            },
        )

        transaction.set(
            buyer_ledger_ref,
            {
                "userId": buyer_user_id,
                "videoId": video_id,
                "type": "spent",
                "amount": VIDEO_PRICE,
                "reason": "Purchased skill video",
                "relatedUserId": creator_user_id,
                "purchaseId": purchase_key,
                "createdAt": now,
            },
        )

        transaction.set(
            creator_ledger_ref,
            {
                "userId": creator_user_id,
                "videoId": video_id,
                "type": "earned",
                "amount": VIDEO_PRICE,
                "reason": "Video purchase",
                "relatedUserId": buyer_user_id,
                "purchaseId": purchase_key,
                "createdAt": now,
            },
        )

        return {
            "success": True,
            "alreadyPurchased": False,
            "videoId": video_id,
            "buyerUserId": buyer_user_id,
            "creatorUserId": creator_user_id,
            "amount": VIDEO_PRICE,
            "previousBuyerCredits": buyer_credits,
            "newBuyerCredits": new_buyer_credits,
            "previousCreatorCredits": creator_credits,
            "newCreatorCredits": new_creator_credits,
            "reason": "Video purchased successfully.",
        }

    return apply_purchase(transaction)

from pathlib import Path
import shutil

from firebase import db


# ============================================================
# SKILL EXCHANGE — FULL TEST DATA RESET
# ============================================================
#
# This script:
#   1. Deletes all videoUploads documents
#   2. Deletes all approvedVideoContent documents
#   3. Deletes all videoPurchases documents
#   4. Deletes all creditTransactions documents
#   5. Deletes all locally stored videos
#   6. Clears the backend temp directory
#   7. Resets every user's credits to 10
#
# It DOES NOT delete:
#   - Firebase Authentication accounts
#   - users documents themselves
#   - user profiles / skills
#   - exchangeRequests
#   - learningRequests
#   - communityPosts
#
# Nothing destructive happens unless you type RESET.
# ============================================================


COLLECTIONS_TO_CLEAR = [
    "videoUploads",
    "approvedVideoContent",
    "videoPurchases",
    "creditTransactions",
]

USERS_COLLECTION = "users"
STARTING_CREDITS = 10

BASE_DIR = Path(__file__).resolve().parent
VIDEOS_DIR = BASE_DIR / "videos"
TEMP_DIR = BASE_DIR / "temp"


def get_documents(collection_name):
    return list(db.collection(collection_name).stream())


def count_documents(collection_name):
    return len(get_documents(collection_name))


def delete_documents(collection_name):
    documents = get_documents(collection_name)

    if not documents:
        print(f"{collection_name}: nothing to delete")
        return 0

    deleted = 0

    # Firestore batches support up to 500 writes.
    for start in range(0, len(documents), 450):
        batch = db.batch()
        chunk = documents[start:start + 450]

        for document in chunk:
            batch.delete(document.reference)

        batch.commit()
        deleted += len(chunk)

    print(f"{collection_name}: deleted {deleted}")
    return deleted


def reset_user_credits():
    users = get_documents(USERS_COLLECTION)

    if not users:
        print("users: no user documents found")
        return 0

    updated = 0

    # Keep every existing user field/profile intact.
    for start in range(0, len(users), 450):
        batch = db.batch()
        chunk = users[start:start + 450]

        for document in chunk:
            batch.update(
                document.reference,
                {
                    "credits": STARTING_CREDITS,
                },
            )

        batch.commit()
        updated += len(chunk)

    print(
        f"users: reset credits to "
        f"{STARTING_CREDITS} for {updated} users"
    )

    return updated


def count_local_files(directory):
    if not directory.exists():
        return 0

    return sum(
        1
        for path in directory.rglob("*")
        if path.is_file()
    )


def clear_local_directory(directory):
    if not directory.exists():
        print(f"{directory.name}: directory does not exist")
        return 0

    file_count = count_local_files(directory)

    # Remove everything inside the directory but keep the
    # directory itself so the backend can continue using it.
    for child in directory.iterdir():
        if child.is_dir():
            shutil.rmtree(child)
        else:
            child.unlink()

    print(
        f"{directory.name}: deleted "
        f"{file_count} local files"
    )

    return file_count


def main():
    print()
    print("=" * 70)
    print("SKILL EXCHANGE — FULL TEST DATA RESET")
    print("=" * 70)
    print()
    print("Current data:")
    print()

    totals = {}

    for collection in COLLECTIONS_TO_CLEAR:
        count = count_documents(collection)
        totals[collection] = count
        print(f"  {collection:<24} {count}")

    user_count = count_documents(USERS_COLLECTION)
    video_file_count = count_local_files(VIDEOS_DIR)
    temp_file_count = count_local_files(TEMP_DIR)

    print(f"  {'users':<24} {user_count}")
    print(f"  {'local video files':<24} {video_file_count}")
    print(f"  {'temp files':<24} {temp_file_count}")

    print()
    print("-" * 70)
    print("THIS WILL:")
    print("-" * 70)
    print("  DELETE all Skill Exchange video/test records")
    print("  DELETE all duplicate-content claim records")
    print("  DELETE all purchase/access test records")
    print("  DELETE all credit transaction history")
    print("  DELETE all locally stored test videos")
    print("  CLEAR backend temporary files")
    print(f"  RESET every user's credits to {STARTING_CREDITS}")
    print()
    print("THIS WILL NOT:")
    print("  Delete Firebase Authentication accounts")
    print("  Delete users/profile documents")
    print("  Delete exchangeRequests")
    print("  Delete learningRequests")
    print("  Delete communityPosts")
    print()
    print("=" * 70)
    confirmation = input(
        "Type RESET to permanently continue: "
    ).strip()

    if confirmation != "RESET":
        print()
        print("RESET CANCELLED. No data was changed.")
        return

    print()
    print("=" * 70)
    print("STARTING RESET...")
    print("=" * 70)
    print()

    # 1. Delete Skill Exchange Firestore collections.
    for collection in COLLECTIONS_TO_CLEAR:
        delete_documents(collection)

    # 2. Reset user balances while preserving profiles.
    reset_user_credits()

    # 3. Delete local uploaded videos.
    clear_local_directory(VIDEOS_DIR)

    # 4. Delete temporary/proxy files.
    clear_local_directory(TEMP_DIR)

    print()
    print("=" * 70)
    print("RESET COMPLETE")
    print("=" * 70)
    print()
    print("Fresh Skill Exchange state:")
    print("  videoUploads           -> empty")
    print("  approvedVideoContent   -> empty")
    print("  videoPurchases        -> empty")
    print("  creditTransactions    -> empty")
    print(f"  user credits           -> {STARTING_CREDITS}")
    print("  local videos           -> deleted")
    print("  temp files             -> deleted")
    print()
    print("Firebase Authentication accounts were preserved.")
    print("User profiles and skills were preserved.")
    print()
    print("You can now restart FastAPI and begin fresh testing.")
    print()


if __name__ == "__main__":
    main()
import os

import firebase_admin
from firebase_admin import credentials
from firebase_admin import firestore


# ============================================================
# FIREBASE SERVICE ACCOUNT
# ============================================================

SERVICE_ACCOUNT_PATH = os.getenv(
    "FIREBASE_SERVICE_ACCOUNT"
)


if not SERVICE_ACCOUNT_PATH:
    raise RuntimeError(
        "FIREBASE_SERVICE_ACCOUNT environment "
        "variable is not set."
    )


if not os.path.exists(SERVICE_ACCOUNT_PATH):
    raise RuntimeError(
        "Firebase service account file was not found:\n"
        f"{SERVICE_ACCOUNT_PATH}"
    )


# ============================================================
# INITIALIZE FIREBASE
# ============================================================

if not firebase_admin._apps:

    credential = credentials.Certificate(
        SERVICE_ACCOUNT_PATH
    )

    firebase_admin.initialize_app(
        credential
    )


# ============================================================
# FIRESTORE CLIENT
# ============================================================

db = firestore.client()
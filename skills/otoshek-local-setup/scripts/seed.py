"""Add the local admin user, or the Stripe products. Run from the project folder: seed.py admin | seed.py stripe

Never prints the Stripe key.
"""
import os
import sys

sys.path.insert(0, os.getcwd())
import django  # noqa: E402

os.environ.setdefault("DJANGO_SETTINGS_MODULE", f"{os.environ['PKG']}.settings")
django.setup()

if sys.argv[1] == "admin":
    from django.contrib.auth import get_user_model

    users = get_user_model().objects
    if users.filter(username="admin").exists():
        print("admin already exists")
    else:
        users.create_superuser(username="admin", email="admin@example.com", password="admin1234")
        print("admin created")

elif sys.argv[1] == "stripe":
    from django.conf import settings
    from django.core.management import call_command

    try:
        from billing.management.stripe_provisioning import provision_account_api_key

        provision_account_api_key(settings.STRIPE_SECRET_KEY)
    except ImportError:
        from djstripe.models import APIKey

        APIKey.objects.get_or_create_by_api_key(settings.STRIPE_SECRET_KEY)
    print("Stripe key connected")
    # Not "plan": current dj-stripe versions no longer have it, and the whole sync stops.
    call_command("djstripe_sync_models", "product", "price", "customer", "paymentmethod", "subscription")
    from djstripe.models import Price

    known = dict(Price.objects.values_list("id", "active"))
    for tier in ("STARTER", "STANDARD", "PREMIUM"):
        for period in ("MONTHLY", "YEARLY"):
            name = f"STRIPE_{tier}_{period}_PRICE_ID"
            active = known.get(os.environ.get(name, "").strip())
            print("MISS" if active is None else "ok  " if active else "OLD ", name)


import os
import sys
import django

# Set up Django environment
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'CyberCP.settings')
django.setup()

from django.core.management import execute_from_command_line

if __name__ == '__main__':
    print("Running migrations for Shared Hosting UX Refactor...")
    try:
        print("Making migrations for loginSystem...")
        execute_from_command_line(['manage.py', 'makemigrations', 'loginSystem'])
        print("Applying migrations for loginSystem...")
        execute_from_command_line(['manage.py', 'migrate', 'loginSystem'])
        print("Migrations completed successfully!")
    except Exception as e:
        print(f"Migration failed: {e}")
        sys.exit(1)

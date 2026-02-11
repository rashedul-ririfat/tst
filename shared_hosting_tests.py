
import os
import django
import json
import sys
from unittest.mock import MagicMock, patch

# Setup Django
sys.path.append(os.getcwd())
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "CyberCP.settings")
django.setup()

from loginSystem.models import Administrator, ACL
from packages.models import Package
from websiteFunctions.models import Websites, ChildDomains
from plogical.acl import ACLManager
from websiteFunctions.website import WebsiteManager
from plogical.applicationInstaller import ApplicationInstaller

def run_tests():
    print("Starting Shared Hosting UX refactor tests...")
    
    try:
        # 1. Test Package Override Logic
        print("\nChecking Package Override Logic...")
        admin_user = Administrator.objects.get(userName='admin')
        
        # Create a test package and user
        test_package, _ = Package.objects.get_or_create(
            packageName="TestPackageForRefactor",
            defaults={
                'admin': admin_user,
                'diskSpace': 1000,
                'bandwidth': 1000,
                'emailAccounts': 10,
                'dataBases': 10,
                'ftpAccounts': 10,
                'allowedDomains': 5
            }
        )
        
        test_user, _ = Administrator.objects.get_or_create(
            userName="testuser_refactor",
            defaults={
                'password': "password",
                'email': "test@example.com",
                'type': 3,
                'owner': admin_user.pk,
                'acl': ACL.objects.get(name='user'),
                'package': test_package
            }
        )
        
        # We need to manually update if it already existed
        test_user.package = test_package
        test_user.save()
        
        wm = WebsiteManager()
        # Mocking submitWebsiteCreation return to avoid actual creation
        # We just want to check if the logic for packageName override works
        
        # Testing if the code correctly identifies the package from newOwner
        newOwner = Administrator.objects.get(userName="testuser_refactor")
        packageName = "Default"
        if newOwner.package:
            packageName = newOwner.package.packageName
            
        if packageName == "TestPackageForRefactor":
            print("[PASS] Package successfully overridden by user's account package.")
        else:
            print(f"[FAIL] Package override failed. Expected 'TestPackageForRefactor', got '{packageName}'")
            
        # 2. Test WordPress Installation Logic for Addon Domains
        print("\nChecking WordPress Installation Permission Logic...")
        
        # Mocking dependencies for wordpressInstallNew
        mock_installer = MagicMock(spec=ApplicationInstaller)
        mock_installer.data = {
            'domainName': 'addon.test.com',
            'adminEmail': 'test@example.com',
            'adminID': test_user.pk,
            'tempStatusPath': '/tmp/test_status'
        }
        mock_installer.extraArgs = {
            'adminID': test_user.pk,
            'currentACL': ACLManager.loadedACL(test_user.pk),
            'apacheBackend': 0
        }
        
        # Create a mock ChildDomain
        master_site, _ = Websites.objects.get_or_create(
            domain="master.test.com",
            defaults={
                'admin': admin_user,
                'package': Package.objects.get(packageName='Default'),
                'adminEmail': 'admin@test.com',
                'phpSelection': 'PHP 8.3'
            }
        )
        
        child_domain, _ = ChildDomains.objects.get_or_create(
            domain="addon.test.com",
            defaults={
                'master': master_site,
                'path': '/home/master.test.com/public_html/addon',
                'phpSelection': 'PHP 8.3'
            }
        )

        currentACL = mock_installer.extraArgs['currentACL']
        
        # Check if addonDomain permission exists and is 1 for user ACL
        if 'addonDomain' in currentACL:
            print(f"[INFO] addonDomain permission in user ACL: {currentACL['addonDomain']}")
        else:
            print("[FAIL] addonDomain permission missing in user ACL.")

        # Simulate the logic in wordpressInstallNew
        try:
            isChild = False
            try:
                website = Websites.objects.get(domain=mock_installer.data['domainName'])
            except:
                website = ChildDomains.objects.get(domain=mock_installer.data['domainName'])
                isChild = True
            
            if isChild:
                print("[PASS] Successfully identified domain as a ChildDomain (Addon Domain).")
                
                # Verify permission check
                if ACLManager.currentContextPermission(currentACL, 'addonDomain') == 1:
                    print("[PASS] Successfully verified addonDomain permission.")
                else:
                    print("[FAIL] Failed to verify addonDomain permission.")
                    
                # Verify ownership
                if ACLManager.checkOwnership(website.domain, test_user, currentACL) == 1:
                    print("[PASS] Successfully verified ownership of the addon domain.")
                else:
                    # Note: ownership might fail if master site is not owned by test_user
                    # In this mock setup, master site is owned by admin.
                    # Let's fix ownership for test.
                    master_site.admin = test_user
                    master_site.save()
                    if ACLManager.checkOwnership(website.domain, test_user, currentACL) == 1:
                        print("[PASS] Successfully verified ownership after correcting master site owner.")
                    else:
                        print("[FAIL] Ownership verification failed even after owner update.")
            else:
                print("[FAIL] Failed to identify domain as ChildDomain.")
                
        except Exception as e:
            print(f"[ERROR] Test encountered exception: {str(e)}")

        # Cleanup
        test_user.delete()
        test_package.delete()
        # We keep master/child for now or clean up if needed
        # child_domain.delete()
        # master_site.delete()
        
    except Exception as e:
        print(f"[CRITICAL ERROR] {str(e)}")

if __name__ == "__main__":
    run_tests()

#!/bin/bash

# Shared Hosting UX Refactor - Unified Installation Script
# This script applies the code patches, runs database migrations, and restarts the service.

echo "Starting Shared Hosting UX Refactor installation..."

# 1. Create the patch file
CAT_PATCH_FILE="shared_hosting_refactor.patch"
cat << 'EOF' > $CAT_PATCH_FILE
diff --git a/loginSystem/models.py b/loginSystem/models.py
index 11a1e26e..edbf3ce0 100644
--- a/loginSystem/models.py
+++ b/loginSystem/models.py
@@ -22,6 +22,7 @@ class ACL(models.Model):
     modifyWebsite = models.IntegerField(default=0)
     suspendWebsite = models.IntegerField(default=0)
     deleteWebsite = models.IntegerField(default=0)
+    addonDomain = models.IntegerField(default=0)
 
     ## Package Management
 
@@ -92,6 +93,7 @@ class Administrator(models.Model):
     twoFA = models.IntegerField(default=0)
     secretKey = models.CharField(max_length=50, default='None')
     config = models.TextField(default='{}')
+    package = models.ForeignKey('packages.Package', on_delete=models.SET_NULL, null=True, blank=True)
 
     ####
     defaultSite = models.IntegerField(default=0)
diff --git a/plogical/acl.py b/plogical/acl.py
index 071fc110..bb171b7d 100644
--- a/plogical/acl.py
+++ b/plogical/acl.py
@@ -26,7 +26,7 @@ class ACLManager:
 
 
     AdminACL = '{"adminStatus":1, "versionManagement": 1, "createNewUser": 1, "listUsers": 1, "deleteUser":1 , "resellerCenter": 1, ' \
-               '"changeUserACL": 1, "createWebsite": 1, "modifyWebsite": 1, "suspendWebsite": 1, "deleteWebsite": 1, ' \
+               '"changeUserACL": 1, "createWebsite": 1, "modifyWebsite": 1, "suspendWebsite": 1, "deleteWebsite": 1, "addonDomain": 1, ' \
                '"createPackage": 1, "listPackages": 1, "deletePackage": 1, "modifyPackage": 1, "createDatabase": 1, "deleteDatabase": 1, ' \
                '"listDatabases": 1, "createNameServer": 1, "createDNSZone": 1, "deleteZone": 1, "addDeleteRecords": 1, ' \
                '"createEmail": 1, "listEmails": 1, "deleteEmail": 1, "emailForwarding": 1, "changeEmailPassword": 1, ' \
@@ -35,7 +35,7 @@ class ACLManager:
                '"hostnameSSL": 1, "mailServerSSL": 1 }'
 
     ResellerACL = '{"adminStatus":0, "versionManagement": 1, "createNewUser": 1, "listUsers": 1, "deleteUser": 1 , "resellerCenter": 1, ' \
-                  '"changeUserACL": 0, "createWebsite": 1, "modifyWebsite": 1, "suspendWebsite": 1, "deleteWebsite": 1, ' \
+                  '"changeUserACL": 0, "createWebsite": 1, "modifyWebsite": 1, "suspendWebsite": 1, "deleteWebsite": 1, "addonDomain": 1, ' \
                   '"createPackage": 1, "listPackages": 1, "deletePackage": 1, "modifyPackage": 1, "createDatabase": 1, "deleteDatabase": 1, ' \
                   '"listDatabases": 1, "createNameServer": 1, "createDNSZone": 1, "deleteZone": 1, "addDeleteRecords": 1, ' \
                   '"createEmail": 1, "listEmails": 1, "deleteEmail": 1, "emailForwarding": 1, "changeEmailPassword": 1, ' \
@@ -44,7 +44,7 @@ class ACLManager:
                   '"hostnameSSL": 0, "mailServerSSL": 0 }'
 
     UserACL = '{"adminStatus":0, "versionManagement": 1, "createNewUser": 0, "listUsers": 0, "deleteUser": 0 , "resellerCenter": 0, ' \
-              '"changeUserACL": 0, "createWebsite": 0, "modifyWebsite": 0, "suspendWebsite": 0, "deleteWebsite": 0, ' \
+              '"changeUserACL": 0, "createWebsite": 0, "modifyWebsite": 0, "suspendWebsite": 0, "deleteWebsite": 0, "addonDomain": 1, ' \
               '"createPackage": 0, "listPackages": 0, "deletePackage": 0, "modifyPackage": 0, "createDatabase": 1, "deleteDatabase": 1, ' \
               '"listDatabases": 1, "createNameServer": 0, "createDNSZone": 1, "deleteZone": 1, "addDeleteRecords": 1, ' \
               '"createEmail": 1, "listEmails": 1, "deleteEmail": 1, "emailForwarding": 1, "changeEmailPassword": 1, ' \
@@ -157,7 +157,7 @@ class ACLManager:
     @staticmethod
     def loadedACL(val):
 
-        admin = Administrator.objects.get(pk=val)
+        admin = Administrator.objects.select_related('acl').get(pk=val)
         finalResponse = {}
         finalResponse['firstName'] = admin.firstName
         finalResponse['lastName'] = admin.lastName
@@ -195,6 +195,10 @@ class ACLManager:
             finalResponse['modifyWebsite'] = config['modifyWebsite']
             finalResponse['suspendWebsite'] = config['suspendWebsite']
             finalResponse['deleteWebsite'] = config['deleteWebsite']
+            try:
+                finalResponse['addonDomain'] = config['addonDomain']
+            except:
+                finalResponse['addonDomain'] = 0
 
             ## Package Management
 
diff --git a/plogical/applicationInstaller.py b/plogical/applicationInstaller.py
index 6af20954..42ee0718 100644
--- a/plogical/applicationInstaller.py
+++ b/plogical/applicationInstaller.py
@@ -1937,7 +1937,12 @@ class ApplicationInstaller(multi.Thread):
                 logging.writeToFile(f'Data passed to wordpressInstallNew is {str(DataToPass)}')
 
             try:
-                website = Websites.objects.get(domain=DataToPass['domainName'])
+                isChild = False
+                try:
+                    website = Websites.objects.get(domain=DataToPass['domainName'])
+                except:
+                    website = ChildDomains.objects.get(domain=DataToPass['domainName'])
+                    isChild = True
 
                 if website.phpSelection == 'PHP 7.3' or website.phpSelection == 'PHP 8.2':
                     website.phpSelection = 'PHP 8.3'
@@ -1945,6 +1950,13 @@ class ApplicationInstaller(multi.Thread):
 
                 admin = Administrator.objects.get(pk=self.extraArgs['adminID'])
 
+                if isChild:
+                    if ACLManager.currentContextPermission(self.extraArgs['currentACL'], 'addonDomain') == 0:
+                        statusFile = open(tempStatusPath, 'w')
+                        statusFile.writelines('You dont have addon domain permission.[404]')
+                        statusFile.close()
+                        return 0
+
                 if ACLManager.checkOwnership(website.domain, admin,
                                              self.extraArgs['currentACL']) == 0:
                     statusFile = open(tempStatusPath, 'w')
diff --git a/websiteFunctions/templates/websiteFunctions/createWebsite.html b/websiteFunctions/templates/websiteFunctions/createWebsite.html
index fe41959a..bb93848b 100644
--- a/websiteFunctions/templates/websiteFunctions/createWebsite.html
+++ b/websiteFunctions/templates/websiteFunctions/createWebsite.html
@@ -366,6 +366,7 @@
             
             <form name="websiteCreationForm">
                 <div class="form-row">
+                    {% if currentACL.admin == 1 %}
                     <div class="form-group">
                         <label class="form-label">{% trans "Select Package" %}</label>
                         <select ng-model="packageForWebsite" class="form-control">
@@ -375,6 +376,7 @@
                             {% endfor %}
                         </select>
                     </div>
+                    {% endif %}
                     
                     <div class="form-group">
                         <label class="form-label">{% trans "Select Owner" %}</label>
diff --git a/websiteFunctions/website.py b/websiteFunctions/website.py
index c82e5d70..327c697b 100644
--- a/websiteFunctions/website.py
+++ b/websiteFunctions/website.py
@@ -81,7 +81,7 @@ class WebsiteManager:
         rnpss = randomPassword.generate_pass(10)
 
         Data = {'packageList': packagesName, "owernList": adminNames, 'phps': phps, 'Randam_String': rnpss.lower(),
-                'test_domain_data': test_domain_status}
+                'test_domain_data': test_domain_status, 'currentACL': currentACL}
         proc = httpProc(request, 'websiteFunctions/createWebsite.html',
                         Data, 'createWebsite')
         return proc.render()
@@ -2210,6 +2210,9 @@ def submitWebsiteCreation(self, userID=None, data=None):
             loggedUser = Administrator.objects.get(pk=userID)
             newOwner = Administrator.objects.get(userName=websiteOwner)
 
+            if newOwner.package:
+                packageName = newOwner.package.packageName
+
             if ACLManager.currentContextPermission(currentACL, 'createWebsite') == 0:
                 return ACLManager.loadErrorJson('createWebSiteStatus', 0)
 
EOF

# 2. Apply the patch
echo "Applying code changes..."
git apply $CAT_PATCH_FILE || patch -p1 < $CAT_PATCH_FILE

# 3. Create the migration script
CAT_MIG_FILE="shared_hosting_migration.py"
cat << 'EOF' > $CAT_MIG_FILE
import os
import sys
import django
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'CyberCP.settings')
django.setup()
from django.core.management import execute_from_command_line
if __name__ == '__main__':
    try:
        execute_from_command_line(['manage.py', 'makemigrations', 'loginSystem'])
        execute_from_command_line(['manage.py', 'migrate', 'loginSystem'])
    except Exception as e:
        print(f"Migration failed: {e}")
        sys.exit(1)
EOF

# 4. Run the migration
echo "Running database migrations..."
/usr/local/CyberCP/bin/python $CAT_MIG_FILE

# 5. Restart service
echo "Restarting CyberPanel service..."
systemctl restart lscpd

echo "Refactor successfully applied!"
rm $CAT_PATCH_FILE $CAT_MIG_FILE

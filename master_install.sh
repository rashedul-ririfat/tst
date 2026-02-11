#!/bin/bash

# =================================================================
# CyberPanel Master Installer + Shared Hosting UX Refactor (Ubuntu)
# =================================================================

# 1. Install Official CyberPanel
echo "Step 1: Installing Official CyberPanel..."
echo "This takes 5-10 minutes. Please follow the on-screen prompts."
bash <(curl https://cyberpanel.net/install.sh || wget -O - https://cyberpanel.net/install.sh)

# 2. Refactor Logic (Run this after install)
echo "---------------------------------------------------------------"
echo "Step 2: Applying Shared Hosting UX Refactor..."
echo "---------------------------------------------------------------"

sudo python3 -c "
import os

def apply(f, s, r):
    if not os.path.exists(f): 
        print(f'Missing: {f}')
        return
    c = open(f).read()
    if s in c and r not in c:
        open(f, 'w').write(c.replace(s, r))
        print(f'Updated: {f}')

# Models
apply('/usr/local/CyberCP/loginSystem/models.py', 
      'deleteWebsite = models.IntegerField(default=0)', 
      'deleteWebsite = models.IntegerField(default=0)\n    addonDomain = models.IntegerField(default=0)')
apply('/usr/local/CyberCP/loginSystem/models.py', 
      \"config = models.TextField(default='{}')\", 
      \"config = models.TextField(default='{}')\\n    package = models.ForeignKey('packages.Package', on_delete=models.SET_NULL, null=True, blank=True)\")

# ACL strings
apply('/usr/local/CyberCP/plogical/acl.py', '\"deleteWebsite\": 1, ', '\"deleteWebsite\": 1, \"addonDomain\": 1, ')
apply('/usr/local/CyberCP/plogical/acl.py', '\"deleteWebsite\": 0, ', '\"deleteWebsite\": 0, \"addonDomain\": 1, ')
apply('/usr/local/CyberCP/plogical/acl.py', 
      'admin = Administrator.objects.get(pk=val)', 
      'admin = Administrator.objects.select_related(\"acl\").get(pk=val)')

# Template logic in website.py
apply('/usr/local/CyberCP/websiteFunctions/website.py', 
      \"'test_domain_data': test_domain_status}\", 
      \"'test_domain_data': test_domain_status, 'currentACL': currentACL}\")
apply('/usr/local/CyberCP/websiteFunctions/website.py', 
      'newOwner = Administrator.objects.get(userName=websiteOwner)', 
      'newOwner = Administrator.objects.get(userName=websiteOwner)\\n\\n            if newOwner.package:\\n                packageName = newOwner.package.packageName')

# UI Template masking
ui_p = '/usr/local/CyberCP/websiteFunctions/templates/websiteFunctions/createWebsite.html'
if os.path.exists(ui_p):
    ui_c = open(ui_p).read()
    s_ui = '<div class=\"form-group\">\\n                        <label class=\"form-label\">{% trans \"Select Package\" %}</label>'
    r_ui = '{% if currentACL.admin == 1 %}\\n                    ' + s_ui
    if s_ui in ui_c and '{% if currentACL.admin == 1 %}' not in ui_c:
        ui_c = ui_c.replace(s_ui, r_ui)
        ui_c = ui_c.replace('</select>\\n                    </div>', '</select>\\n                    </div>\\n                    {% endif %}')
        open(ui_p, 'w').write(ui_c)
        print('Updated UI Template.')
"

echo "Step 3: Database Migrations..."
sudo /usr/local/CyberCP/bin/python /usr/local/CyberCP/manage.py makemigrations loginSystem
sudo /usr/local/CyberCP/bin/python /usr/local/CyberCP/manage.py migrate loginSystem

echo "Step 4: Restarting CyberPanel..."
sudo systemctl restart lscpd

echo "Done! CyberPanel is now installed with Shared Hosting Refactor."

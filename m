From: Hugo Sales <hugo@hsal.es>
Date: Sun, 27 Dec 2026 22:04:05 +0000
Subject: [PATCH 3/4] platform/asus: asus-armoury: Support custom show for
 read-only groups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-asus-wmi-egpu-notify-v1-3-9ff6ad3a6f91@hsal.es>
References: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
In-Reply-To: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>, 
 Ahmed Yaseen <yaseen@ghoul.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2487; i=hugo@hsal.es;
 h=from:subject:message-id; bh=KsRh4Fv2PJ9CMkmcL8z6ZR+tqS5TacmBq7fUJ6KwnRY=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsg27g9Mj8s+5el5Yev3N/c6sDceehDTwM08quB1w/
 UyLVLpA6peOUhYGMS4GWTFFFt0bngwsEyfPzCl6vgRmDisTyBAGLk4BmIiCOyNDQ+nhVa1uFb43
 OnJV9txjUf0ql3CcfdqTVTM7PR/FXjldwPBXOuYKvyhbR0J62Vm11uvczprsXxe+4TbKl2jRazB
 iWcIBAFALR0Q=
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The macros for read-only groups always generate the show function for
current_value, but egpu_connected needs its own to notify userspace when
the state changes. Move everything except the show function to
__ATTR_RO_GROUP_ENUM(), and add ASUS_ATTR_GROUP_BOOL_RO_CUSTOM_SHOW() on
top of it

No functional change

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/platform/asus/asus-armoury.h | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/platform/asus/asus-armoury.h b/drivers/platform/asus/asus-armoury.h
index 723cbec85915a..10907aa60f06f 100644
--- a/drivers/platform/asus/asus-armoury.h
+++ b/drivers/platform/asus/asus-armoury.h
@@ -138,8 +138,8 @@ ssize_t armoury_attr_uint_show(struct kobject *kobj, struct kobj_attribute *attr
 	}								\
 	DEFINE_SIMPLE_SYSFS_GROUP_VISIBLE(_attrname)
 
-#define __ATTR_RO_INT_GROUP_ENUM(_attrname, _wmi, _fsname, _possible, _dispname)\
-	ASUS_WMI_SHOW_INT(_attrname##_current_value, _wmi);		\
+/* Requires <_attrname>_current_value_show() */
+#define __ATTR_RO_GROUP_ENUM(_attrname, _wmi, _fsname, _possible, _dispname)	\
 	static struct kobj_attribute attr_##_attrname##_current_value =		\
 		__ASUS_ATTR_RO(_attrname, current_value);			\
 	__ATTR_SHOW_FMT(display_name, _attrname, "%s\n", _dispname);		\
@@ -160,6 +160,10 @@ ssize_t armoury_attr_uint_show(struct kobject *kobj, struct kobj_attribute *attr
 		.attrs = _attrname##_attrs					\
 	}
 
+#define __ATTR_RO_INT_GROUP_ENUM(_attrname, _wmi, _fsname, _possible, _dispname)\
+	ASUS_WMI_SHOW_INT(_attrname##_current_value, _wmi);			\
+	__ATTR_RO_GROUP_ENUM(_attrname, _wmi, _fsname, _possible, _dispname)
+
 #define __ATTR_RW_INT_GROUP_ENUM(_attrname, _minv, _maxv, _wmi, _fsname,\
 				 _possible, _dispname)			\
 	__WMI_STORE_INT(_attrname##_current_value, _minv, _maxv, _wmi,	\
@@ -205,6 +209,9 @@ ssize_t armoury_attr_uint_show(struct kobject *kobj, struct kobj_attribute *attr
 #define ASUS_ATTR_GROUP_BOOL_RO(_attrname, _fsname, _wmi, _dispname)	\
 	__ATTR_RO_INT_GROUP_ENUM(_attrname, _wmi, _fsname, "0;1", _dispname)
 
+/* Requires <_attrname>_current_value_show() */
+#define ASUS_ATTR_GROUP_BOOL_RO_CUSTOM_SHOW(_attrname, _fsname, _wmi, _dispname)\
+	__ATTR_RO_GROUP_ENUM(_attrname, _wmi, _fsname, "0;1", _dispname)
 
 #define ASUS_ATTR_GROUP_BOOL_RW(_attrname, _fsname, _wmi, _dispname)	\
 	__ATTR_RW_INT_GROUP_ENUM(_attrname, 0, 1, _wmi, _fsname, "0;1", _dispname)

-- 
2.56.1


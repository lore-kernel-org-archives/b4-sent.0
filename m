From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 29 Dec 2026 14:44:37 +0000
Subject: [PATCH v2] usb: gadget: uvc: do not make configfs attributes
 world-writable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-usb-uvc-configfs-perm-v2-1-c2dec0c803ae@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBREr0K6toQWRHHlPQyLUn/hY6Ckn1YJ4
 e4WPICZ1Utm5q2MwCEQuyUrcxCQ0I4R5ClhulNjCxyfkZnMZCmkzLmnhvugubajwdYQn8ANvMn
 BZJmpzFVeWNxODgx+jt9H/WPyTQ963s/2Roc0W7cc4iD23j9HEDymKotCq0Kdhbn3agAi9V7Ap
 dqm/sXqbdu+JQhf0dQAAAA=
X-Change-ID: 20261223-usb-uvc-configfs-perm-b3ef00f9f827
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Keisuke Tsukuda <tkdkei@outlook.jp>, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555479; l=2491;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=5jSrONUWnIac9gM3jTmUmXKohkukWuxXXzfaoVsHaYY=;
 b=RoF1in6AhV99nvCrCMmXnQqypjqLXRLSUaAso7hURjqjH8pvMhOtFD2ouFfn0HAiXubGUGCdc
 ZY1g1xnI9SWD7SPMkc+yG/tYxRfawZ4291jsRqyhCPBOtar1a2uKk7D
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 27681abc4295 ("usb: gadget: uvc: fix permissions of configfs
attributes") restored write access to the UVC_ATTR() attributes with
S_IWUGO instead of S_IWUSR, so every one of them has been mode 0666
since. configfs directories are 0755, so any local user can rewrite the
descriptors of a UVC function that root has set up but not yet bound:
the control header, the processing unit, camera and output terminal
fields, and the format, frame and color matching attributes. The host
sees the result the next time the gadget is bound.

For example, on a stock 7.0 kernel with a uvc.0 function created by
root:

  $ cd .../uvc.0/control/terminal/camera/default
  $ sudo -u nobody sh -c 'echo 0 > bmControls'; cat bmControls
  0 0 0

Use 0644, which matches CONFIGFS_ATTR() and every other configfs
attribute in the tree. sysfs rejects other-writable attributes at
build time with VERIFY_OCTAL_PERMISSIONS().

Fixes: 27681abc4295 ("usb: gadget: uvc: fix permissions of configfs attributes")
Cc: stable@vger.kernel.org
Tested-by: Keisuke Tsukuda <tkdkei@outlook.jp>
Reviewed-by: Keisuke Tsukuda <tkdkei@outlook.jp>
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Found while auditing other-writable kernel interfaces with LLM
assistance; reproduced as uid nobody on a stock 7.0 kernel.
---
Changes in v2:
- Changelog: the streaming header attributes are read-only and not
  affected (Keisuke Tsukuda). No code change.
- Add Tested-by and Reviewed-by from Keisuke Tsukuda.
- Link to v1: https://patch.msgid.link/20261223-usb-uvc-configfs-perm-v1-1-19644ca4a51f@jamessawyer.co.uk
---
 drivers/usb/gadget/function/uvc_configfs.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/usb/gadget/function/uvc_configfs.c b/drivers/usb/gadget/function/uvc_configfs.c
index 70a1415ea401..1f58291eb23d 100644
--- a/drivers/usb/gadget/function/uvc_configfs.c
+++ b/drivers/usb/gadget/function/uvc_configfs.c
@@ -24,7 +24,7 @@
 #define UVC_ATTR(prefix, cname, aname) \
 static struct configfs_attribute prefix##attr_##cname = { \
 	.ca_name	= __stringify(aname),				\
-	.ca_mode	= S_IRUGO | S_IWUGO,				\
+	.ca_mode	= 0644,					\
 	.ca_owner	= THIS_MODULE,					\
 	.show		= prefix##cname##_show,				\
 	.store		= prefix##cname##_store,			\

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261223-usb-uvc-configfs-perm-b3ef00f9f827

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>


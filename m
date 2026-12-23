From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 12:14:47 +0000
Subject: [PATCH] fbdev: udlfb: make the edid attribute writable only by
 root
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-udlfb-edid-perm-v1-1-5b0d277e11c1@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqEMAxA4atI1gY0ZbR4FXFhbaoR/2hVBsS7T
 0eX3+K9CwJ74QBVcoHnU4KsS0SeJtAN7dIzio0GyqjIiRQednIG2YrFjf2MpXZKlR/SpA3EavP
 s5Psc6+Z1OMzI3f7fwH3/AFR/BP5zAAAA
X-Change-ID: 20261223-udlfb-edid-perm-78f33752828b
To: Bernie Thompson <bernie@plugable.com>, Helge Deller <deller@gmx.de>
Cc: linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798028087; l=1779;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=Q1KCkNWLqnFzXdbPtUXLooHRB4v/QrnYxl7Mj8QfxJU=;
 b=0jBf25GPVR1CRLkJgPMPVTERcciNp1YPYEJqgLxtdxB958rhXWTta9G2HWri4ty9FVmwkV99/
 sCZ8bmWiD2JC65hQBJsPxnbPPTSRDkUnSyEG3YZ9WuciAoe0rvsnLwb
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The edid sysfs attribute of a DisplayLink framebuffer is mode 0666.
Writing 128 bytes to it makes edid_store() call dlfb_setup_modes(),
which throws away the mode list, re-reads the EDID from the display
over USB and rebuilds the list. If the display does not return a usable
EDID, the written one is parsed instead and, once accepted, the display
is reprogrammed with dlfb_ops_set_par(). The write is refused only
while the framebuffer is open.

So any local user can make the driver rebuild its mode list at will
and, when the display has no readable EDID, pick the video mode and
feed the EDID parser data of their choosing. Supplying a backup EDID
is an administrator's job: make the attribute 0644, like metrics_reset
beside it, which is already S_IWUSR.

Fixes: 8ef8cc4fca4a ("staging: udlfb: support for writing backup EDID to sysfs file")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Found while auditing other-writable kernel interfaces with LLM
assistance; verified by reading the source.
---
 drivers/video/fbdev/udlfb.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/video/fbdev/udlfb.c b/drivers/video/fbdev/udlfb.c
index 8b7b4bdac4fb..685c82de4895 100644
--- a/drivers/video/fbdev/udlfb.c
+++ b/drivers/video/fbdev/udlfb.c
@@ -1520,7 +1520,7 @@ static ssize_t metrics_reset_store(struct device *fbdev,
 
 static const struct bin_attribute edid_attr = {
 	.attr.name = "edid",
-	.attr.mode = 0666,
+	.attr.mode = 0644,
 	.size = EDID_LENGTH,
 	.read = edid_show,
 	.write = edid_store

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261223-udlfb-edid-perm-78f33752828b

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>


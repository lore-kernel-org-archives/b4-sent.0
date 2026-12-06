From: Yihan Yang <yihany5@illinois.edu>
Date: Sun, 06 Dec 2026 16:40:40 -0600
Subject: [PATCH] most: configfs: reject link names that do not fit in
 mdev_link->name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-l964-most-common-make-item-v1-1-5a5cc6d167c1@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAGfkFWsC/yXNQQrCMBCF4auUWTuQhtCgVxEXaTKtY00imVSE0
 rs36vKDx/82ECpMApdug0JvFs6poT914O8uzYQcmkErPfRaGVzGdcbneTAYs1T0OcacMLqlLSt
 FtIG08aSsswFa5VVo4s/v4Xr7W9bxQb5+s7DvB/P0K2aDAAAA
X-Change-ID: 20261204-kbug-l964-most-common-make-item-7de24ce07a7d
To: Parthiban Veerasooran <parthiban.veerasooran@microchip.com>, 
 Christian Gromm <christian.gromm@microchip.com>
Cc: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-kernel@vger.kernel.org, Yihan Yang <yihany5@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796596839; l=3580;
 i=yihany5@illinois.edu; s=20261202; h=from:subject:message-id;
 bh=e23OtQZgAnM/sCKJkJ30lyE0A26yBVXoj1+juH2BnmA=;
 b=umPSqZjj4k/o9FAiS+sjdA6RafQcZj7vyZCTeVjZ1RVh/xWAhxFi9g0YA991fiYq3/8zmU/Nt
 2SuXpA1zOWRAl3rnmyNBUQnFFOtcso/mKlgaeB0AOGGoWZghVJP/Gs4
X-Developer-Key: i=yihany5@illinois.edu; a=ed25519;
 pk=ARRu2uE58lMxOa0a0T9PhX70oHN1wkRQMsWDfHrM3tE=
X-Endpoint-Received: by B4 Relay for yihany5@illinois.edu/20261202 with auth_id=1716
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

most_common_make_item() and most_snd_grp_make_item() copy the name of
the new configfs directory into mdev_link->name with strcpy(). The
field is MAX_STRING_SIZE (80) bytes, but the name comes from mkdir(2)
in configfs and can be up to NAME_MAX (255) bytes. Nothing checks its
length before the copy.

A name of 80 characters or more therefore writes past name[] into the
device and channel fields that follow it in the same object, and a
name of 240 characters or more also into comp. With
CONFIG_FORTIFY_SOURCE the copy is caught and the kernel BUG()s:

  strcpy: detected buffer overflow: 201 byte write of buffer size 80
  kernel BUG at lib/string_helpers.c:1044!
  Call Trace:
   __fortify_panic
   most_common_make_item
   configfs_mkdir
   vfs_mkdir

Without it, the overflow goes unnoticed: in most_common_make_item()
the component name set just before the copy can be overwritten, and
in both callbacks the name stored for the link runs on into the
device field.

Reject such names with -ENAMETOOLONG before allocating anything, and
use strscpy() for the copy.

Found by a static analysis tool.

Fixes: c3bb9d883f1a ("staging: most: configfs: reduce array size")
Signed-off-by: Yihan Yang <yihany5@illinois.edu>
---
Tested on next-20261201 (x86_64, FORTIFY_SOURCE + KASAN, QEMU): mkdir of
a 200-character name under /sys/kernel/config/most_cdev triggers 'strcpy:
detected buffer overflow: 201 byte write of buffer size 80' without this
patch; with it, mkdir fails with ENAMETOOLONG. A short name works on both.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/most/configfs.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/most/configfs.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/most/configfs.c b/drivers/most/configfs.c
index 8f5158d95bc3..039c1f8d8465 100644
--- a/drivers/most/configfs.c
+++ b/drivers/most/configfs.c
@@ -426,6 +426,9 @@ static struct config_item *most_common_make_item(struct config_group *group,
 	struct mdev_link *mdev_link;
 	struct most_common *mc = to_most_common(group->cg_subsys);
 
+	if (strlen(name) >= sizeof(mdev_link->name))
+		return ERR_PTR(-ENAMETOOLONG);
+
 	mdev_link = kzalloc_obj(*mdev_link);
 	if (!mdev_link)
 		return ERR_PTR(-ENOMEM);
@@ -443,7 +446,7 @@ static struct config_item *most_common_make_item(struct config_group *group,
 		strcpy(mdev_link->comp, "net");
 	else if (!strcmp(group->cg_item.ci_namebuf, "most_video"))
 		strcpy(mdev_link->comp, "video");
-	strcpy(mdev_link->name, name);
+	strscpy(mdev_link->name, name);
 	return &mdev_link->item;
 }
 
@@ -526,13 +529,16 @@ static struct config_item *most_snd_grp_make_item(struct config_group *group,
 {
 	struct mdev_link *mdev_link;
 
+	if (strlen(name) >= sizeof(mdev_link->name))
+		return ERR_PTR(-ENAMETOOLONG);
+
 	mdev_link = kzalloc_obj(*mdev_link);
 	if (!mdev_link)
 		return ERR_PTR(-ENOMEM);
 
 	config_item_init_type_name(&mdev_link->item, name, &mdev_link_type);
 	mdev_link->create_link = false;
-	strcpy(mdev_link->name, name);
+	strscpy(mdev_link->name, name);
 	strcpy(mdev_link->comp, "sound");
 	return &mdev_link->item;
 }

---
base-commit: 693c2e04e3f1d4c59af236e1211b7b8cb165a790
change-id: 20261204-kbug-l964-most-common-make-item-7de24ce07a7d

Best regards,
--  
Yihan Yang <yihany5@illinois.edu>


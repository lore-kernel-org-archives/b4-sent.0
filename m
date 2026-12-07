From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 07 Dec 2026 15:38:05 -0600
Subject: [PATCH] btrfs: scrub: reject a device without a bdev
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l1907-v1-1-4d7a6790a616@gmail.com>
X-B4-Tracking: v=1; b=H4sIADwnF2sC/yXMQQ5AMBSE4avIW2uijZC6ilhQg4cgrYpE3F2xm
 28x/0UOluGoiC6yONjxugTIOCIz1EsPwW0wqURlUiW5mBrfi1nqMKF1mgIm011L4bBZdHx+sbL
 67Xwzwuxvge77Aeu56wpuAAAA
X-Change-ID: 20261207-kbug-l1907-e9944eec69fd
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Arne Jansen <sensille@gmx.net>, 
 linux-btrfs@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796679485; l=1713;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=K+JgaQp0dbSyx9abHRbShUsSVnCSFL0L8NUD28a0G7c=;
 b=Cp2sK/BvyyfHlhI9QwZgOPUQrXk+9/ilfV/ZMi8U1cAPLuuRkwcLxkY3L9BjTOPGwKa5vFWl4
 VpSNuzU+qd4BCHrJmIfLpVejTVoTmVglxbzdtuuyih+4rLMBn5KyTsF
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a device missing at a degraded mount is rescanned,
device_list_add() clears BTRFS_DEV_STATE_MISSING but leaves
device->bdev NULL. btrfs_scrub_dev() only rejects MISSING devices and
skips the WRITEABLE check for read-only scrubs, so a read-only scrub
of that device reaches scrub_supers() and oopses on the NULL bdev.

Reject such a device with -ENODEV, as for a missing one.

Found by a static analysis tool.

Fixes: a2de733c78fa ("btrfs: scrub")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/btrfs/scrub.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/btrfs/scrub.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/btrfs/scrub.c b/fs/btrfs/scrub.c
index 17e7dad4a624..bc1fede5e16a 100644
--- a/fs/btrfs/scrub.c
+++ b/fs/btrfs/scrub.c
@@ -3150,8 +3150,8 @@ int btrfs_scrub_dev(struct btrfs_fs_info *fs_info, u64 devid, u64 start,
 
 	mutex_lock(&fs_info->fs_devices->device_list_mutex);
 	dev = btrfs_find_device(fs_info->fs_devices, &args);
-	if (!dev || (test_bit(BTRFS_DEV_STATE_MISSING, &dev->dev_state) &&
-		     !is_dev_replace)) {
+	if (!dev || ((test_bit(BTRFS_DEV_STATE_MISSING, &dev->dev_state) ||
+		      !dev->bdev) && !is_dev_replace)) {
 		mutex_unlock(&fs_info->fs_devices->device_list_mutex);
 		ret = -ENODEV;
 		goto out;

---
base-commit: 0c59b2952abe1ac9ca1a5112645445720df07e17
change-id: 20261207-kbug-l1907-e9944eec69fd

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>


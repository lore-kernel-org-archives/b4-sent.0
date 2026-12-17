From: Malcolm Macdonald <malcmacd@gmail.com>
Date: Thu, 17 Dec 2026 23:11:05 +1100
Subject: [PATCH] ubi: fastmap: Don't erase outdated anchors on a read-only
 attach
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ubi-ro-anchor-v1-1-071ec384b589@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMPQqEMBBA4avI1A6YYPy7iljE7KhjkchElwXx7
 ka3/Ir3TogkTBG67AShL0cOPkHlGbjF+pmQP8mgC10prWo8RkYJaL1bgqAzpqDGTsa0JaRmE5r
 49/764e94jCu5/ZnAdd0zxFDocQAAAA==
X-Change-ID: 20261217-ubi-ro-anchor-c550e8af5594
To: Richard Weinberger <richard@nod.at>, 
 Zhihao Cheng <chengzhihao1@huawei.com>, 
 Miquel Raynal <miquel.raynal@bootlin.com>, 
 Vignesh Raghavendra <vigneshr@ti.com>
Cc: Sascha Hauer <s.hauer@pengutronix.de>, linux-mtd@lists.infradead.org, 
 stable@vger.kernel.org, Malcolm Macdonald <malcmacd@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797509468; l=5294;
 i=malcmacd@gmail.com; s=b4-relay; h=from:subject:message-id;
 bh=zduYFNvzmjjknKZeFjcuFZeXOCrRIpAIQQtFi8Z7xfs=;
 b=i7mljvLdfgsnu1xLkpJjDCUe++Sk9f4jeBgVZnvYNMVPR39jXy9+Vwlwspf+WT0u40/4F7UhX
 ZK7v9aZ8wFXB9v0/r3a38yGUMemIi1PHHkg9pwtpVYFlPYwXEt8SulS
X-Developer-Key: i=malcmacd@gmail.com; a=ed25519;
 pk=lNfzs8hyfkJEtisQEVZrLloLvayK2UW73syodewlHPE=
X-Endpoint-Received: by B4 Relay for malcmacd@gmail.com/b4-relay with auth_id=1785
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit f78e5623f45b ("ubi: fastmap: Erase outdated anchor PEBs
during attach"), ubi_wl_init() synchronously erases every fastmap
anchor PEB that the attach doesn't use, so that a later power cut
can't leave an old anchor for the next fastmap attach to find. On a
read-only attach (a write-protected MTD device, or any other reason
for ubi->ro_mode) that erase fails with -EROFS, ubi_wl_init() fails,
and so does the whole attach:

  ubi0 error: ubi_io_sync_erase: read-only mode
  ubi0 error: ubi_attach_mtd_dev: failed to attach mtd1, error -30

An attach with fastmap off meets such anchors on any device that has
a fastmap, because its full scan counts even the current fastmap's
anchor as outdated. Fastmap off is the default for the ubi.mtd=
parameter (enable_fm unset) and what ubiattach --disable-fastmap asks
for, so a device with a fastmap can't be attached read-only that way
at all. With fastmap on it happens when a power cut during a fastmap
update left the previous anchor next to the new one. A read-only
attach is what a boot loader or rescue system uses precisely because
it must not write, so the device becomes unreadable where it is needed
most.

A read-only attach doesn't need the erase. It writes nothing, so it
can't run the fastmap update that f78e5623f45b protects against, and
it leaves the flash as it found it: the next read-write attach sees
the same anchors and handles them as it would have anyway. Schedule
their erasure like any other outdated fastmap PEB instead; the
background thread doesn't run work in read-only mode, and
shutdown_work() drops the work at detach.

Reproducer with stock drivers (fastmap-enabled UBI as a module):

  truncate -s 64M /tmp/ubi.img; losetup /dev/loop0 /tmp/ubi.img
  modprobe cmdlinepart 'mtdparts=rodisk:-(ubi-ro)ro'
  modprobe block2mtd block2mtd=/dev/loop0,128KiB,rwdisk  # mtd0
  ubiformat -y /dev/mtd0
  modprobe ubi fm_autoconvert=1
  ubiattach -p /dev/mtd0
  ubidetach -p /dev/mtd0               # writes a fastmap
  rmmod ubi block2mtd
  modprobe block2mtd block2mtd=/dev/loop0,128KiB,rodisk  # mtd1 is ro
  modprobe ubi mtd=ubi-ro              # -EROFS without this change

Tested on x86_64 in KVM, with UBI built from this tree with
CONFIG_MTD_UBI_FASTMAP:
 - the commands above, and the same steps with data in a static
   volume: without this change the read-only attaches with fastmap off
   (ubi.mtd= and ubiattach -f) fail with -EROFS; with it they attach
   by full scan, the data reads back, the image is unchanged, and the
   next read-write attach still attaches by fastmap. A read-only
   ubiattach with fastmap allowed attaches by fastmap either way;
 - a simulated NAND (16 KiB pages, 512 PEBs) that counts program and
   erase operations: after 40 power cuts spread over the 33 program
   and erase operations of a detach's fastmap update, each followed by
   a write-protected attach with fastmap allowed, 3/40 of those attach
   without this change and 40/40 with it. None of them writes, and the
   read-write attach after each cut succeeds.
Also on an iPad mini 1 (s5l8942x, raw NAND) with a 6.12 kernel that
has the same change: its backup boot loader attaches the NAND
write-protected, and now boots with the main kernel's fastmap on the
flash.

This change was developed with an AI coding assistant (Anthropic's
Claude, run through Hermes Agent): it traced the bug, wrote the fix and
this changelog, and ran the tests described above.

Fixes: f78e5623f45b ("ubi: fastmap: Erase outdated anchor PEBs during attach")
Cc: stable@vger.kernel.org
Signed-off-by: Malcolm Macdonald <malcmacd@gmail.com>
---
Not done: the mainline code ran only in KVM on x86_64 (UBI built from
this tree as a module, with CONFIG_MTD_UBI_FASTMAP), on block2mtd and
on a simulated NAND; the run on real NAND (an iPad mini 1) used a 6.12
kernel with the same hunk. ubi.mtd= was tested as a module parameter,
not on the kernel command line with UBI built in. nandsim was not used:
it has no way to make the device read-only, hence block2mtd with an
mtdparts "ro" partition. A script that runs the reproducer with data
checks in a static volume is available on request.
---
 drivers/mtd/ubi/wl.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/mtd/ubi/wl.c b/drivers/mtd/ubi/wl.c
index 5a0db928a..694dcbdee 100644
--- a/drivers/mtd/ubi/wl.c
+++ b/drivers/mtd/ubi/wl.c
@@ -1892,8 +1892,13 @@ int ubi_wl_init(struct ubi_device *ubi, struct ubi_attach_info *ai)
 			 * must make sure that the fastmap attach code doesn't
 			 * find any outdated fastmap anchors, hence we erase the
 			 * outdated fastmap anchor PEBs synchronously here.
+			 *
+			 * A read-only attach can't erase anything and doesn't
+			 * need to: it writes nothing, so the next read-write
+			 * attach finds the flash unchanged and handles these
+			 * anchors itself.
 			 */
-			if (aeb->vol_id == UBI_FM_SB_VOLUME_ID)
+			if (aeb->vol_id == UBI_FM_SB_VOLUME_ID && !ubi->ro_mode)
 				sync = true;
 
 			err = erase_aeb(ubi, aeb, sync);

---
base-commit: d6ed2c3c5bb60dc173b2edf38044695b6aefedd2
change-id: 20261217-ubi-ro-anchor-c550e8af5594

Best regards,
--  
Malcolm Macdonald <malcmacd@gmail.com>


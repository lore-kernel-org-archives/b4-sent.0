From: Brandon Busacker <bbusacker@micron.com>
Date: Tue, 15 Dec 2026 16:19:34 -0700
Subject: [PATCH] nvme: allow Host Behavior Support Set Features passthrough
 again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-nvme-hbs-passthru-v1-1-31c798fbf08e@micron.com>
X-B4-Tracking: v=1; b=H4sIAAXLIWsC/yXMTQqEMAxA4atI1hMwxYrOVcSFP9FGmCqNiiDe3
 eosv8V7JygHYYVvckLgXVRmH0GfBDrX+JFR+mgwqcnJkEW//xhdq7g0qqsLG1pbUkbWUNEzxG4
 JPMjxPqv6b93aibv1GcF13fMwpsp1AAAA
X-Change-ID: 20261215-nvme-hbs-passthru-5591415218de
To: Keith Busch <kbusch@kernel.org>, Jens Axboe <axboe@kernel.dk>, 
 Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Weidong Zhu <weizhu@fiu.edu>, Chao Shi <coshi036@gmail.com>, 
 Sungwoo Kim <iam@sung-woo.kim>, Dave Tian <daveti@purdue.edu>
Cc: linux-nvme@lists.infradead.org, stable@vger.kernel.org, 
 Brandon Busacker <bbusacker@micron.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797376782; l=4855;
 i=bbusacker@micron.com; s=20261215; h=from:subject:message-id;
 bh=YdDFkMLCbcDthvsJwQWEqKEKijcV/hW3sPBJ2OI8vCY=;
 b=gQopBKUYsja78Tc9WW8B94WtKKat9eh/YihGG0koKq1lxJV0Fdkzk+KbY4sxsxHdR5LG2obC2
 20o+RRWgBG9D/zKLr0r7Cctfhr30x1KByN7cjZ99gVa08Bv9DY6tcFg
X-Developer-Key: i=bbusacker@micron.com; a=ed25519;
 pk=v7PRSmvZA2+7wVZTe1/fso05ON3zlwcHVXvjM3xvwpI=
X-Endpoint-Received: by B4 Relay for bbusacker@micron.com/20261215 with auth_id=1892
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 1161be71d1ec ("nvme: reject passthrough of driver-managed Set
Features") rejects admin passthrough of Set Features for Host Behavior
Support (FID 16h) unconditionally, before the CAP_SYS_ADMIN check, so
even root now gets -EACCES.

That breaks existing userspace. The Extended Telemetry Data Area 4
Supported (ETDAS) field lives in the Host Behavior Support data
structure, and a host must set it before a controller will report
Telemetry Data Area 4. libnvme's libnvme_set_etdas() and
libnvme_clear_etdas() do a Get Features, flip only the ETDAS byte and
issue Set Features, and nvme-cli uses them to bracket Data Area 4
retrieval in "nvme telemetry-log --data-area=4" and in the ocp,
samsung and sandisk plugins. Since that commit the Set Features
fails with -EACCES even as root: nvme-cli 3.x then aborts Data Area 4
retrieval with "Failed to set ETDAS bit", and nvme-cli 2.x ignores the
error and reads the log without ETDAS set.

The driver does not track ETDAS, and nothing in the driver depends on
it. The fields the driver does set in this feature, ACRE and LBAFEE,
are written again by nvme_configure_host_options() on every controller
init and reset, and libnvme preserves them via read-modify-write. A
privileged user who clears them deliberately is in no different a
position than with the other state-changing admin commands that
CAP_SYS_ADMIN already permits.

Drop NVME_FEAT_HOST_BEHAVIOR from the reject list so that it goes back
to the CAP_SYS_ADMIN check, and note why in the comment. The other
features that commit rejects (KATO on non-fabrics, Host Memory
Buffer, Number of Queues, APST) are unchanged.

Tested in QEMU 8.2.2 (emulated nvme controller, which implements Host
Behavior Support and sets CTRATT.ELBAS) by running, as root, the same
Get/modify/Set sequence libnvme uses:

                                  base           patched
  Set HBS etdas=1                 -EACCES        ok, Get: etdas=1 lbafee=1
  Set HBS etdas=0                 -EACCES        ok, Get: etdas=0 lbafee=1
  Set APST (still rejected)       -EACCES        -EACCES
  etdas=1, then NVME_IOCTL_RESET  n/a            Get: etdas=0 lbafee=1

Also tested on hardware: a Micron 7500 PRO (MTFDKCC3T8TGP, LPA bit 6
set) passed through to an Amazon Linux 2023 guest. As root, with
"nvme set-feature -f 0x16" and "nvme telemetry-log -d 4" (nvme-cli
2.13):

  AL2023 kernel 6.1.190 (no backport)     Set HBS ok, DA4 pulled
  AL2023 kernel6.12 6.12.114              Set HBS -EACCES
  amazon-6.12.y 6.12.116 built as-is      Set HBS -EACCES
  same tree + this patch                  Set HBS ok, Get: etdas=1,
                                          restore ok, DA4 pulled

The Set HBS column is from a direct "nvme set-feature". nvme-cli 2.13
"telemetry-log -d 4" exits 0 on all four kernels, because it ignores a
failed ETDAS set.

This patch, its changelog and the tests were drafted with an AI
coding assistant (Claude Opus 5.5) and reviewed by the submitter.

Fixes: 1161be71d1ec ("nvme: reject passthrough of driver-managed Set Features")
Cc: stable@vger.kernel.org
Cc: Chao Shi <coshi036@gmail.com>
Signed-off-by: Brandon Busacker <bbusacker@micron.com>
---
Found while helping a customer pull Telemetry Data Area 4 on an Amazon
Linux 2023 kernel6.12 host: nvme-cli 3.x fails with "Failed to set
ETDAS bit" on kernels carrying 1161be71d1ec (stable 6.6.157+,
6.12.110+, 6.18.52+, 7.2.6+, mainline 7.3+). Test details are in the
changelog. The hunk applies unchanged to linux-next 20261215 and to
amazon-6.12.y.
---
 drivers/nvme/host/ioctl.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/nvme/host/ioctl.c b/drivers/nvme/host/ioctl.c
index a87c9ca9d..022e7947e 100644
--- a/drivers/nvme/host/ioctl.c
+++ b/drivers/nvme/host/ioctl.c
@@ -41,13 +41,17 @@ static bool nvme_admin_cmd_allowed(struct nvme_ctrl *ctrl,
 		 * userspace leaves it unable to react correctly. Keep Alive is
 		 * only armed for fabrics - on other transports it has no
 		 * reserved tag and harms idle power states.
+		 *
+		 * Host Behavior Support is intentionally not rejected: userspace
+		 * toggles its ETDAS field around Telemetry Data Area 4 retrieval,
+		 * which the driver does not manage. The fields the driver does
+		 * set (ACRE, LBAFEE) are written again on every controller init.
 		 */
 		switch (le32_to_cpu(c->features.fid) & 0xff) {
 		case NVME_FEAT_KATO:
 			if (ctrl->ops->flags & NVME_F_FABRICS)
 				break;
 			fallthrough;
-		case NVME_FEAT_HOST_BEHAVIOR:
 		case NVME_FEAT_HOST_MEM_BUF:
 		case NVME_FEAT_NUM_QUEUES:
 		case NVME_FEAT_AUTO_PST:

---
base-commit: 741be8d29b7ed4f9410ff8e70589e93b816f150a
change-id: 20261215-nvme-hbs-passthru-5591415218de

Best regards,
--  
Brandon Busacker <bbusacker@micron.com>


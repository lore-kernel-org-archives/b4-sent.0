From: Weidong Wang <weidongw@illinois.edu>
Date: Sat, 05 Dec 2026 18:20:30 -0600
Subject: [PATCH] scsi: qla2xxx: Fix inverted nx_pcibase check in probe
 error path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-kbug-l1307-v1-1-55b80ff0d1c6@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAE2qFGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNT3eyk0nTdHENjA3NdC4tkS/NEkzQjIwMLJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaAOJN9p9uAAAA
X-Change-ID: 20261205-kbug-l1307-88c97a4f2208
To: Nilesh Javali <njavali@marvell.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: GR-QLogic-Storage-Upstream@marvell.com, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 linux-scsi@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796516429; l=1535;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=PCBGbFVuN0pYdsTgpdyxOTlOuTc3jLlxGTcil8XyYWc=;
 b=fItyedQvBcTDYfMwyJ4zOibdwwXU1jtltmeNHyBCOxmfL5qux8oxVsl98Huo3vcI/GRDjQLWR
 Sj2pP4VtClfCXieJ60EpBW81auz5+/+ZNPOzf5L3TixfSFZtcpkxgG/
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The probe error path for P3P adapters calls iounmap() on ha->nx_pcibase
only when the pointer is NULL, so the BAR0 mapping is leaked when probe
fails after qla82xx_iospace_config() mapped it, for example when the
doorbell ioremap() fails.

Unmap nx_pcibase when it is set.

Found by a static analysis tool.

Fixes: 0a63ad12e3ef ("[SCSI] qla2xxx: Dont clear drv active on iospace config failure.")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/scsi/qla2xxx/qla_os.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/scsi/qla2xxx/qla_os.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/scsi/qla2xxx/qla_os.c b/drivers/scsi/qla2xxx/qla_os.c
index 3c412c7fb6fe..0d1641bc1050 100644
--- a/drivers/scsi/qla2xxx/qla_os.c
+++ b/drivers/scsi/qla2xxx/qla_os.c
@@ -3774,7 +3774,7 @@ qla2x00_probe_one(struct pci_dev *pdev, const struct pci_device_id *id)
 
 iospace_config_failed:
 	if (IS_P3P_TYPE(ha)) {
-		if (!ha->nx_pcibase)
+		if (ha->nx_pcibase)
 			iounmap((device_reg_t *)ha->nx_pcibase);
 		if (!ql2xdbwr)
 			iounmap((device_reg_t *)ha->nxdb_wr_ptr);

---
base-commit: 0fbf78feb38a18c9eb49f67ad3d3095d11c46295
change-id: 20261205-kbug-l1307-88c97a4f2208

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>


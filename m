From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:31 +0100
Subject: [PATCH wireless-next 4/7] wifi: mwifiex: fix races between device
 removal and the iface work
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-4-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=3846;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=RCfubi1PL1uH1KYdYIddxnESuIYaCzncVjJBCAiYItQ=;
 b=Vv8gGFcbt4L3MVeetHDmoDSicpf71bgjsQLXcjnOS0OtxtPAYQEG86GVP0peNIAapvPYL58pc
 tCXS3e3/CgXCCZOS8HXW5XHu2oDGckNW7x22Sk6CTmFeXkk8OzYkUOa
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

The SDIO and PCIe remove callbacks tear down the adapter without
synchronizing with the iface work (card reset / firmware dump). A card
reset requested before or during removal, e.g. by a command timeout
while the shutdown commands are sent, can run mwifiex_shutdown_sw() and
mwifiex_reinit_sw() concurrently with mwifiex_remove_card(), both
tearing down the same adapter, or use the adapter after it has been
freed.

Disable the iface work at the start of the remove callbacks, so that
any running work is waited for and no new one can be queued.

Also, when the firmware fails to come up, card->adapter is cleared by
unregister_dev() but a firmware dump can still be requested through the
devcoredump sysfs interface, and the iface work then dereferences a
NULL adapter. Skip the requested operations when no adapter is
attached.

Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/pcie.c | 15 +++++++++++----
 drivers/net/wireless/marvell/mwifiex/sdio.c | 15 +++++++++++----
 2 files changed, 22 insertions(+), 8 deletions(-)

diff --git a/drivers/net/wireless/marvell/mwifiex/pcie.c b/drivers/net/wireless/marvell/mwifiex/pcie.c
index ecbe864b0..ba3b71127 100644
--- a/drivers/net/wireless/marvell/mwifiex/pcie.c
+++ b/drivers/net/wireless/marvell/mwifiex/pcie.c
@@ -434,6 +434,11 @@ static void mwifiex_pcie_remove(struct pci_dev *pdev)
 
 	card = pci_get_drvdata(pdev);
 
+	/* Make sure no card reset / firmware dump runs concurrently with, or
+	 * after, the teardown below.
+	 */
+	disable_work_sync(&card->work);
+
 	wait_for_completion(&card->fw_done);
 
 	adapter = card->adapter;
@@ -2829,13 +2834,15 @@ static void mwifiex_pcie_work(struct work_struct *work)
 {
 	struct pcie_service_card *card =
 		container_of(work, struct pcie_service_card, work);
+	struct mwifiex_adapter *adapter = card->adapter;
 
+	/* card->adapter is cleared when the firmware failed to come up */
 	if (test_and_clear_bit(MWIFIEX_IFACE_WORK_DEVICE_DUMP,
-			       &card->work_flags))
-		mwifiex_pcie_device_dump_work(card->adapter);
+			       &card->work_flags) && adapter)
+		mwifiex_pcie_device_dump_work(adapter);
 	if (test_and_clear_bit(MWIFIEX_IFACE_WORK_CARD_RESET,
-			       &card->work_flags))
-		mwifiex_pcie_card_reset_work(card->adapter);
+			       &card->work_flags) && adapter)
+		mwifiex_pcie_card_reset_work(adapter);
 }
 
 /* This function dumps FW information */
diff --git a/drivers/net/wireless/marvell/mwifiex/sdio.c b/drivers/net/wireless/marvell/mwifiex/sdio.c
index 417dc2649..6b18b4b07 100644
--- a/drivers/net/wireless/marvell/mwifiex/sdio.c
+++ b/drivers/net/wireless/marvell/mwifiex/sdio.c
@@ -853,6 +853,11 @@ mwifiex_sdio_remove(struct sdio_func *func)
 	if (!card)
 		return;
 
+	/* Make sure no card reset / firmware dump runs concurrently with, or
+	 * after, the teardown below.
+	 */
+	disable_work_sync(&card->work);
+
 	wait_for_completion(&card->fw_done);
 
 	adapter = card->adapter;
@@ -3020,13 +3025,15 @@ static void mwifiex_sdio_work(struct work_struct *work)
 {
 	struct sdio_mmc_card *card =
 		container_of(work, struct sdio_mmc_card, work);
+	struct mwifiex_adapter *adapter = card->adapter;
 
+	/* card->adapter is cleared when the firmware failed to come up */
 	if (test_and_clear_bit(MWIFIEX_IFACE_WORK_DEVICE_DUMP,
-			       &card->work_flags))
-		mwifiex_sdio_device_dump_work(card->adapter);
+			       &card->work_flags) && adapter)
+		mwifiex_sdio_device_dump_work(adapter);
 	if (test_and_clear_bit(MWIFIEX_IFACE_WORK_CARD_RESET,
-			       &card->work_flags))
-		mwifiex_sdio_card_reset_work(card->adapter);
+			       &card->work_flags) && adapter)
+		mwifiex_sdio_card_reset_work(adapter);
 }
 
 /* This function resets the card */

-- 
2.39.5


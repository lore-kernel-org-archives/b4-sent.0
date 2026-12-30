From: Igor Velkov <iav@iav.lv>
Date: Wed, 30 Dec 2026 03:12:07 +0000
Subject: [PATCH 2/2] arm: mvebu: helios4: enable btrfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-helios4-bootstd-v1-2-1236ecbaa98c@iav.lv>
References: <20261230-helios4-bootstd-v1-0-1236ecbaa98c@iav.lv>
In-Reply-To: <20261230-helios4-bootstd-v1-0-1236ecbaa98c@iav.lv>
To: u-boot@lists.u-boot-project.org
Cc: Dennis Gilmore <dgilmore@redhat.com>, Tom Rini <trini@konsulko.com>, 
 Stefan Roese <stefan.roese@mailbox.org>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=803; i=iav@iav.lv;
 h=from:subject:message-id; bh=9brL8gbtw2PA6N8JrJIkQa5CXrW1DmASXsSxMbhWOUs=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkmZZ2pPlNF1p6fe7+buen8DvEFi7dsPD3RaOv5STIRf
 TNOrH/1p6OUhUGMi0FWTJFlwiGNWxlLrv719zB/ADOHlQlkCAMXpwBM5NsEhv+uu9N5dKWvzmJ/
 +kp107L4VZevbX80n0vke255ncidjb9+M/wPi1u+emaQydQpbKemSXLMfZyivZxf51bECbW5Ms5
 dRW5sAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Let standard boot find a system on btrfs. The btrfs support selects
SHA256, so drop that line. The image grows by 66 KiB.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 configs/helios4_defconfig | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/configs/helios4_defconfig b/configs/helios4_defconfig
index 9df0898f7fb..fe33bcd5f01 100644
--- a/configs/helios4_defconfig
+++ b/configs/helios4_defconfig
@@ -50,6 +50,7 @@ CONFIG_CMD_TFTPPUT=y
 CONFIG_CMD_CACHE=y
 CONFIG_CMD_TIME=y
 CONFIG_CMD_SYSBOOT=y
+CONFIG_CMD_BTRFS=y
 CONFIG_ENV_OVERWRITE=y
 CONFIG_ENV_MIN_ENTRIES=128
 CONFIG_ARP_TIMEOUT=200
@@ -82,5 +83,4 @@ CONFIG_SYS_NS16550=y
 CONFIG_KIRKWOOD_SPI=y
 CONFIG_USB=y
 CONFIG_USB_XHCI_HCD=y
-CONFIG_SHA256=y
 # CONFIG_SPL_SHA256 is not set

-- 
2.53.0


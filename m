From: Igor Velkov <iav@iav.lv>
Subject: [PATCH 0/2] arm: mvebu: helios4: standard boot and btrfs
Date: Wed, 30 Dec 2026 03:12:05 +0000
Message-Id: <20261230-helios4-bootstd-v1-0-1236ecbaa98c@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgsmlg5eRRyqjRoQK00RoXh3i
 +Mb/i+gnIQVhqZA4ltU4lmBbQPL7s+NjYRqoI4cUt+ZnQ+Jas0cY9YcjHeEFp1DDgS1uhKv8vz
 HcXrfDzZLppVhAAAA
X-Change-ID: 20261230-helios4-bootstd-a62141661ed2
To: u-boot@lists.u-boot-project.org
Cc: Dennis Gilmore <dgilmore@redhat.com>, Tom Rini <trini@konsulko.com>, 
 Stefan Roese <stefan.roese@mailbox.org>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=772; i=iav@iav.lv;
 h=from:subject:message-id; bh=uTrlDk2/GUl+x/FL5eZ2shuBX5kd/siH4Qjj38FwBS8=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkmZR1KjnNM/8z+l5l9bdoEuSmy/1dsLlO+ze+we7XBy
 yb+fzlzOkpZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEZNgY/mkHlneW7vu6zUzO
 t/bClVMFKuprpr8yrVt/y8K+b121tSQjw6ZHQpNTOua+O36g6U/2y86eDaZ/avizle3k1nKlJDz
 axg0A
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move Helios4 from distro boot to standard boot, and let it boot from
btrfs.

Tested on a Helios4: boots from the SD card with btrfs, from a USB drive
and from a SATA disk that is not the first one. Network boot was tested
only up to fetching the pxelinux config file.

---
Igor Velkov (2):
      arm: mvebu: helios4: switch to standard boot
      arm: mvebu: helios4: enable btrfs

 board/kobol/helios4/helios4.env |  4 +++
 configs/helios4_defconfig       |  5 ++--
 include/configs/helios4.h       | 61 +----------------------------------------
 3 files changed, 8 insertions(+), 62 deletions(-)
---
base-commit: 1f8da958b8a043e343d6e4e20cde117f9b456116
change-id: 20261230-helios4-bootstd-a62141661ed2

Best regards,
-- 
Igor Velkov <iav@iav.lv>


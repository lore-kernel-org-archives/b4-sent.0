From: Igor Velkov <iav@iav.lv>
Subject: [PATCH 0/8] scsi: fix access above 2^32 blocks
Date: Wed, 23 Dec 2026 23:48:04 +0000
Message-Id: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgOaSkWvIg61ppqlSiMiSO9uc
 XzD/y8oJ2GFsXoh8S0qRyxo6wr87uLGKGsxUEO2JTKoXgXdctyMdMmCzvQudL4JdrBQqjNxkOc
 /TnPOH27qadhhAAAA
X-Change-ID: 20261223-scsi-above-2tib-a37af4c0f696
To: Tom Rini <trini@konsulko.com>, 
 Mark Langsdorf <mark.langsdorf@gmail.com>, Andre Przywara <osp@andrep.de>, 
 u-boot@lists.u-boot-project.org, Gabe Black <gabeblack@chromium.org>, 
 Hung-Te Lin <hungte@chromium.org>, 
 Varadarajan Narayanan <quic_varada@quicinc.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Piotr Wilczek <p.wilczek@samsung.com>
Cc: Aswin Murugan <aswin.murugan@oss.qualcomm.com>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Jorge Ramirez-Ortiz <jorge.ramirez@oss.qualcomm.com>, 
 Alexey Charkov <alchark@flipper.net>, 
 =?utf-8?q?=C5=81ukasz_Majewski?= <l.majewski@samsung.com>, 
 Peng Fan <peng.fan@nxp.com>, Casey Connolly <casey.connolly@linaro.org>, 
 Denis Mukhin <dmukhin@ford.com>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Ricardo Pardini <ricardo@pardini.net>, Shi Liang <dolphine1209@gmail.com>, 
 Urvashi Sharma <urvashi.sharma@oss.qualcomm.com>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2061; i=iav@iav.lv;
 h=from:subject:message-id; bh=brgYXOnYm7T7v6Pif5WLVFANrONoJB05sNre7oSJxUc=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sft4Pk5l/dsetYFfza5AdkaHxX3hS3q7u4vU+fyEk
 q8ftXnaUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACaysIaRYVrrxIqyd4x38o7d
 4o7887BaJrjgVpPl9TUpTDxPF0lwxzD8d18zY9eK6sd27mdWLdb20uW8wFAdEfY06ZFI6fIVAZV
 3OQA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

scsi_write(), and scsi_read() without CONFIG_SYS_64BIT_LBA, truncate the
block number to 32 bits. A request above 2^32 blocks (2 TiB with 512-byte
sectors) hits a wrong block and is reported as OK. On a 6 TB SATA disk
"scsi write" to sector 0x100200000 overwrites sector 0x200000.

Patches 1-3 fix READ(16) and READ CAPACITY(16) and add WRITE(16) to the
AHCI emulation, patch 4 uses them. Patches 5 and 6 fix the same truncation
in UNMAP and in the protective MBR. Patches 7 and 8 add a sandbox test.

Tested in QEMU with a 3 TiB AHCI disk on arm and arm64 and with a 17 TiB
UFS disk on arm64. Patches 1-4 are also tested on ODROID-HC4 with a 6 TB
SATA disk, on top of [1].

"gpt write" to an AHCI disk of any size needs patch 3 of [1] too. Without
it the disk is reported one sector too large, and the backup header is
written past the end.

[1] https://lore.kernel.org/r/20261127-rk3588-sata-fixes-v2027-01-v2-0-dbdf7770972a@pardini.net

---
Igor Velkov (8):
      scsi: fix the READ(16) command
      scsi: fix READ CAPACITY(16)
      ata: ahci: support WRITE(16)
      scsi: use READ(16) and WRITE(16) above 2^32 blocks
      scsi: pass a 64-bit block number to UNMAP
      disk: efi: fix the protective MBR above 2^32 blocks
      scsi: sandbox: support writes and 16-byte commands
      test: dm: scsi: access a disk with more than 2^32 blocks

 arch/sandbox/dts/test.dts   |  7 ++++
 disk/part_efi.c             |  3 +-
 drivers/ata/ahci.c          | 38 ++++++++++-----------
 drivers/scsi/sandbox_scsi.c | 18 ++++++++--
 drivers/scsi/scsi.c         | 81 +++++++++++++++++----------------------------
 drivers/scsi/scsi_emul.c    | 35 +++++++++++++++++---
 include/scsi.h              |  3 +-
 include/scsi_emul.h         |  2 +-
 test/dm/scsi.c              | 69 ++++++++++++++++++++++++++++++++++++++
 9 files changed, 177 insertions(+), 79 deletions(-)
---
base-commit: 84728e79de21fa84e80edb8c3242d63919c136c1
change-id: 20261223-scsi-above-2tib-a37af4c0f696

Best regards,
-- 
Igor Velkov <iav@iav.lv>


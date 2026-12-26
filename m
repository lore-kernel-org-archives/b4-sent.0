From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] scsi: ufs: exynos: Add Exynos7420 UFS support
Date: Sat, 26 Dec 2026 11:47:50 +0000
Message-Id: <20261226-scsi-ufs-exynos7420-v1-0-558d7df577f3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw6CMBBFf4XM2iallA7xVwyLPqZaE0A7YDCEf
 7eKy5Oce+4GTDkRw7naINMrcZrGAvWpAn+z45VECoVBSWVqpYxgz0kskQWt73Fi1EqKBgPq0LR
 amhrK8pEppvVXvfQH8+Lu5Odv6m9kei7lbj40cJZJ+GkY0nyupFfOIyHGzury2wYTbINW6q5QJ
 AxBO1Ia+n3/AEJVMCrDAAAA
X-Change-ID: 20261226-scsi-ufs-exynos7420-37d74d354061
To: krzk+dt@kernel.org, robh@kernel.org, 
 James.Bottomley@HansenPartnership.com, mkp@kernel.org, conor+dt@kernel.org, 
 peter.griffin@linaro.org, alim.akhtar@samsung.com
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, beanhuo@micron.com, 
 stanleyjhu@google.com, devicetree@vger.kernel.org, bvanassche@acm.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285670; l=1399;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=KF8PKJV6nfPHaKzqMNRf2S3oCbr3HsPVSYbLss4r4AI=;
 b=3nKb38Smzjd2Ys6gDdGTqhZFXIiH+LrKgHVtKVKEM3KFN4SMiK5I7n/5NPWKDjsBii84x4F92
 ZT6ZHPAEsumCz1ipOt/BeiQ9pY8LVrZ7GZ+zqrNQaBwTrtQm6uGZz8P
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 2-patch series adds Exynos7420 support to the Exynos UFS host
controller driver and its DT binding.

On Exynos7420 (SM-G9209 / Galaxy S6), the UFSP register block is owned
by firmware and must be initialized via Exynos SIP SMC calls rather than
direct non-secure MMIO accesses. samsung,exynos7420-ufs is therefore
added as a standalone compatible without a samsung,exynos7-ufs fallback.

Related changes handled separately:
- APB clock divider and clock-table validation fixes.
- core_clk PRE_CHANGE/POST_CHANGE notification ordering.

Testing:
- The FMP/SMU SMC bypass sequence matches the vendor universal7420
  driver and was exercised on SM-G9209 bring-up kernels.
- This v7.4-rc7 series is compile-tested only (arm64 W=1
  KCFLAGS=-Werror) and DT-schema checked (dt_binding_check).

---
Jiang Tianyou (2):
      dt-bindings: ufs: samsung,exynos-ufs: Add samsung,exynos7420-ufs
      scsi: ufs: exynos: Add Exynos7420 UFS support

 .../bindings/ufs/samsung,exynos-ufs.yaml           |   1 +
 drivers/ufs/host/ufs-exynos.c                      | 104 ++++++++++++++++++---
 drivers/ufs/host/ufs-exynos.h                      |   1 +
 3 files changed, 93 insertions(+), 13 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-scsi-ufs-exynos7420-37d74d354061

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>


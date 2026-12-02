From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Subject: [PATCH 0/2] bus: mhi: host: Do not abort system suspend when the
 MHI device is busy
Date: Wed, 02 Dec 2026 09:43:55 +0100
Message-Id: <20261202-mhi-suspend-fix-v1-0-451bdce5733c@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAEvaD2sC/yWMQQqDQBAEvyJzdmDXg0S/EnIwO504ghvZiSEg/
 t1JvDRUQ9VGhqIw6quNCj5q+soOsa4ojUN+glWcqQlNG314HpVttQVZ+KFfHi4BEpGCSEduLQV
 +/4vX28m23iek9y9D+34ApVCA4nMAAAA=
X-Change-ID: 20261202-mhi-suspend-fix-a80ed1ec0dd9
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>
Cc: mhi@lists.linux.dev, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Abel Vesa <abel.vesa@oss.qualcomm.com>, 
 Len Brown <len.brown@intel.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1713;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=2VVmi4atJdKbt06tYU+GCm9g+0MK8JEjcYGIxW1aUKs=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrD9pRj+Aiu70wXKcGjzuQWIxZWsNX5hF7hcR5+
 ZkOH8z1DA2JATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaw/aUQAKCRBVnxHm/pHO
 9W4fB/9zN1Cj4WPe5TVnsev51MVMrotgRXjVXOhzsW42tgiP65yironXCXletBC5A+NkFPFM/4f
 1CUJT4+hSdu4pWquM5uHXwDFAavbNNkHqFU1/XOMprmZa6Mpw99qaRoqWbJ4GdeOqDz9GKMjD4M
 VoLn8iXkZ8Qz83tWLDmOBMjHTYoVBUP9ToszPs+QM867yQErITCKvmbziLDqpKmHRhTSJ8NYLFU
 cwqJxaHqdFhFFbN/LJynSJy/PcltyeFdLRhNQVFGqDkOO0R9q34h4uVkuPVcT8ikUa7uZbS2X+q
 qPhtq7eeU6afzhDYywuIMkCp5nkmuU3Mw6aY9CBDQ09MmHCq
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series fixes the system suspend issue reported on both Qcom Glymur based
laptops and Lenovo Thinkpad T16. The MHI driver was preventing the system
suspend by erroring out the suspend callback if the device was busy. But now,
the series tries to drain the in flight uplink transfers and proceeds with the
system suspend upon timeout. During resume, the resume callback will recover
the device if needed.

This series supersedes the series from Len Brown [1], which just ignored the
error returned by the suspend callback. That lets system suspend proceed, but
the failed suspend has already cleared MHI_PCI_DEV_SUSPENDED, so the resume
callback bails out early and never recovers a device that lost power while
suspended.

[1] https://lore.kernel.org/mhi/20261113151940.2922539-1-lenb@kernel.org

Testing
=======

I've tested this series on Glymur CRD. But testing needs to be done on Lenovo
Thinkpad T16. I hope Len can test it on his machine.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
Manivannan Sadhasivam (2):
      bus: mhi: host: Add mhi_pm_suspend_force() API
      bus: mhi: host: pci_generic: Use mhi_pm_suspend_force() for system suspend

 drivers/bus/mhi/host/internal.h    |  3 +++
 drivers/bus/mhi/host/pci_generic.c | 18 +++++++++++++-----
 drivers/bus/mhi/host/pm.c          | 38 ++++++++++++++++++++++++++++++++------
 include/linux/mhi.h                | 14 ++++++++++++++
 4 files changed, 62 insertions(+), 11 deletions(-)
---
base-commit: c1d8ed37bf1b82c83c10a390890609e1165bdca4
change-id: 20261202-mhi-suspend-fix-a80ed1ec0dd9

Best regards,
--  
மணிவண்ணன் சதாசிவம்


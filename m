From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v2 0/4] accel/rocket: Fix teardown with a job on the NPU
Date: Fri, 04 Dec 2026 06:35:03 +0000
Message-Id: <20261204-rocket-fixes-v2-0-e9f9bb6f1304@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/1WNzQ6CMBCEX4Xs2Zr+SdCT72E4wLrCqlDTVqIhv
 LstnDx+mZlvZgjkmQKcihk8TRzYjQn0rgDsm7EjwdfEoKUulTJSeIcPiuLGHwqClDUVNtq0RJA
 mL09rkBaXeuPwbu+EMTtyo+cQnf+uf5PKvU2tpfpXT0pIcaxKNHRAaq09d0PDzz26AeplWX5aS
 iDFugAAAA==
X-Change-ID: 20261130-rocket-fixes-e1438ca23bee
To: Tomeu Vizoso <tomeu@tomeuvizoso.net>, Oded Gabbay <ogabbay@kernel.org>
Cc: Heiko Stuebner <heiko@sntech.de>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, 
 Sumit Semwal <sumit.semwal@linaro.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, Midgy BALON <midgy971@gmail.com>, 
 Jiaxing Hu <gahing@gahingwoo.com>, dri-devel@lists.freedesktop.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-media@vger.kernel.org, linaro-mm-sig@lists.linaro.org, 
 stable@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796366104; l=2564;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=mkA6pecDk6VclhQ2YAXyK4UorcCeYT1uusqsNCPmszY=;
 b=cEpF3ZNU5efjugV2xCP9vuuLgzkjgxm/ZdC2FBd/+MKx15pGdc0FUMUDrRhAAdZLoxqRi22OY
 t3loX4APmQWDM+5jkoDTuv/0Tn1ws+ShrAEog0qXxCbbFzWo4cYY9dz
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Four fixes for teardown with a job on the NPU: at file close, in the
timeout reset and at core unbind.

1: wait for the file's jobs before its BOs are released.
2: reset the core before detaching its IOMMU (same change as Midgy
   Balon's RK3568 RFC, linked in the patch).
3: stop the scheduler before releasing the IOMMU group.
4: reset the core at unbind, which also cancels the job on the NPU.

Tested on an Orange Pi 5 (RK3588), 7.3, KASAN. Patches 1-2: 70 SIGKILLs
during inference, no job timeout (before: 12 in 10 kills); 10 faulting
jobs, no IOMMU stall timeout or warning (before: 75 and 10), also with
the next-20261127 rockchip-iommu.c. Patch 3: core unbound while its
timeout handler ran (forced by a test delay): no oops, core rebound,
inference unchanged (before: NULL dereference in iommu_detach_group()).
Patch 4: core unbound with a job running (5 runs), with a hung job (5)
and idle (3): no oops, file close returns, core rebound, inference
unchanged (before: file close hangs on a hung job; the NULL detach from
the interrupt handler follows from the code, I could not trigger it).

Not fixed: a file that stays open across a core unbind keeps a
scheduler entity on the torn-down scheduler (freed run queue, queued
jobs never run). That needs the entity lifetime reworked.

Developed with Claude (Anthropic), which wrote the code and the commit
messages.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Changes in v2:
- New patch 3: stop the scheduler before releasing the IOMMU group
  (Sashiko).
- New patch 4: reset the core at unbind.
- Patch 1: drop a comment that repeated the commit message.
- Patch 2 unchanged.
- Link to v1: https://patch.msgid.link/20261201-rocket-fixes-v1-0-986c3e5ceb44@gmail.com

---
Arun Iyengar (4):
      accel/rocket: Wait for in-flight jobs before releasing the file's BOs
      accel/rocket: Reset the core before detaching its IOMMU
      accel/rocket: Stop the scheduler before releasing the IOMMU group
      accel/rocket: Reset the core at unbind

 drivers/accel/rocket/rocket_core.c |  2 +-
 drivers/accel/rocket/rocket_core.h |  2 ++
 drivers/accel/rocket/rocket_drv.c  | 24 ++++++++++++++++++++++--
 drivers/accel/rocket/rocket_drv.h  |  2 ++
 drivers/accel/rocket/rocket_job.c  | 37 +++++++++++++++++++++++++++++++------
 5 files changed, 58 insertions(+), 9 deletions(-)
---
base-commit: 502ea48d0d8fa5dd0c31dc449efb3d82deef8efe
change-id: 20261130-rocket-fixes-e1438ca23bee

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>


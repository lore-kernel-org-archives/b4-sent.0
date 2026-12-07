From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: peter.wang@mediatek.com, martin.petersen@oracle.com, 
 James.Bottomley@HansenPartnership.com
Cc: chu.stanley@gmail.com, matthias.bgg@gmail.com, 
 angelogioacchino.delregno@collabora.com, louisalexis.eyraud@collabora.com, 
 linux-scsi@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH v4 0/3] scsi: ufs: mediatek: pre-UniPro-1.8 adapt and clock
 scaling fixes
Date: Mon, 07 Dec 2026 06:05:37 +0000
Message-Id: <20261207060537.91526-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796623537; l=2542;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=zT5sU/fFh+qf9m/5xoDV8srwplEtrm8YalCZzcc0giY=;
 b=mNx0F5Uvdk03BDcDRUUQaCNjfkXJacfpIo3N0HeDmG2SIQszMcMkcRimZV6tZswPsrb7s8SlA
 8bnim17PTHOCO6KPr3WsOceZYfufdvmk+eV+T7HlG67rNs0Mvpg5w7U
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three bugs in the MediaTek UFS host driver:

1. Skip ufshcd_dme_configure_adapt() when host->hw_ver.major < 3 so
   pre-UniPro-1.8 hosts do not fail DME-SET on PA_TXHSADAPTTYPE (0x15d4)
   on every power-mode change.
2. Allow _ufs_mtk_clk_scale() to switch ufs_sel when the optional
   ufs_fde clock is absent, matching ufs_mtk_is_clk_scale_ready() and
   removing the need for dummy identical ufs_fde_min_src/ufs_fde_max_src
   DT entries.
3. Round clki->max_freq and clki->min_freq to a clk_round_rate() fixed
   point during ufs_mtk_init_clocks() (when not using PM OPP tables) so
   PLL-derived clocks whose rounded rate differs from the nominal DT
   frequency can scale back up in ufshcd_devfreq_target().

Changes since v3:
- Patch 1: rebased onto linux-next (no code changes).
- Patch 2: carried Reviewed-by from Peter Wang; rebased onto linux-next
  (no code changes).
- Patch 3: addressed Martin K. Petersen's review: skip rounding when
  hba->use_pm_opp is set, iterate clk_round_rate() to a fixed point so
  ufshcd_devfreq_target() re-rounding matches clki->max_freq, and
  snapshot the original bounds before updating clki->curr_freq once so
  max_rounded == orig_min cannot clobber it with min_rounded; dropped
  Peter Wang's Reviewed-by due to code changes.

Changes since v2:
- Patch 1: carried Reviewed-by from Peter Wang.
- Patch 2: rewrote the commit message per Peter Wang's review (dropped
  the MT6789 DT example and explained that making ufs_fde optional lets
  platforms omit dummy identical ufs_fde_min_src/ufs_fde_max_src DT
  entries).
- Patch 3: carried Reviewed-by from Peter Wang.
- Rebased onto linux-next (no code changes).

Changes since v1:
- Patch 1: corrected Fixes tag to 7212d624f863 and clarified mainline
  behavior after d3eba21c7170 vs older stable kernels.
- Patch 3: use IS_ERR_OR_NULL(clki->clk) and cast max_rounded to u64
  before comparing with U32_MAX to avoid 32-bit -Wtype-limits warnings.
- Moved AI assistant disclosure out of commit logs (below --- and in
  this cover letter).

Found on hardware and drafted with an AI coding assistant.

Ilia Snezhkov (3):
  scsi: ufs: mediatek: skip PA_TXHSADAPTTYPE on pre-UniPro-1.8 hosts
  scsi: ufs: mediatek: allow clock scaling when ufs_fde is absent
  scsi: ufs: mediatek: round scalable clock bounds to clk_round_rate()

 drivers/ufs/host/ufs-mediatek.c | 81 +++++++++++++++++++++++++++------
 1 file changed, 68 insertions(+), 13 deletions(-)

-- 
2.54.0 (Apple Git-157)



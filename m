From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Subject: [PATCH 0/2] drm/xe: Fix TLB invalidation signalling during GT
 reset
Date: Mon, 21 Dec 2026 19:07:29 +0530
Message-Id: <20261221-fix-tlb-inval-reset-order-v1-0-345ba3e9df51@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQrCMBCE4auUfXbBpDSgVxEf0maiKyWV3ViE0
 rsb9fGDmX8jgwqMzt1GilVMltLgDh1N91huYEnN5I8+OO8dZ3lznUeWssaZFYbKiyYo53jKQxh
 S6PtI7f9UtPGvfbn+ba/xgal+g7TvHzdpaFN9AAAA
X-Change-ID: 20261221-fix-tlb-inval-reset-order-fa9f565d633a
To: intel-xe@lists.freedesktop.org
Cc: Brian Nguyen <brian3.nguyen@intel.com>, linux-kernel@vger.kernel.org, 
 David Airlie <airlied@gmail.com>, Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Matthew Brost <matthew.brost@intel.com>, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797860249; l=1846;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=0UIQMprso5J0BPdk9Cz8fMkTH1hA7sb89CO7wZdANFM=;
 b=VvQGMGfC1uQeXry8T8p8sVg1NW7oxLS575a15F7blranl+xFt6nFWzVv8zfhOO7y6vSc5oDkw
 sWToEUwhGICD3LW7zhtZQiHP6IhlnHhCvBHVvYBNArsnUKJrSImAPtt
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two issues allow TLB invalidation fences to signal before a GT reset
actually halts engine execution and invalidates TLBs:

1. xe_tlb_inval_reset_timeout() re-arms fence_tdr on system_wq instead
   of tlb_inval->timeout_wq (gt->ordered_wq), allowing -ETIME timeouts
   and devcoredump snapshots to overlap gt_reset_worker().
2. gt_reset_worker() calls xe_tlb_inval_reset() before do_gt_reset(),
   and -ECANCELED sends during the stopped-CT window signal immediately
   inside xe_tlb_inval_issue().

Patch 1 moves xe_tlb_inval_reset_timeout() back onto
tlb_inval->timeout_wq. Patch 2 defers -ECANCELED signalling during
gt_reset_worker() and moves xe_tlb_inval_reset() to right after
do_gt_reset() (before checking err).

Both issues were found by reading the code and have not been reproduced
on hardware. Affected objects were built with W=1, CONFIG_DRM_XE=m, and
CONFIG_DRM_XE_DEBUG=y on x86_64 with no warnings. A separate local
ARCH=um KUnit suite (with LOCKDEP and PROVE_LOCKING) passed 4/4 patched
and failed the 2 targeted subtests unpatched (plus a deprecated
system_wq warning from the workqueue core). This series and cover
letter were drafted with help from an AI coding assistant.

---
Rahul Kumar Rai (2):
      drm/xe: Re-arm TLB invalidation timeout on timeout_wq
      drm/xe: Signal TLB invalidation fences only after the GT reset

 drivers/gpu/drm/xe/xe_gt.c              |  4 ++--
 drivers/gpu/drm/xe/xe_tlb_inval.c       | 25 ++++++++++++++++++++++---
 drivers/gpu/drm/xe/xe_tlb_inval.h       |  1 +
 drivers/gpu/drm/xe/xe_tlb_inval_types.h |  6 ++++++
 4 files changed, 31 insertions(+), 5 deletions(-)
---
base-commit: a8f9a8be95dbb77993dd9cd3479485282bbfbd05
change-id: 20261221-fix-tlb-inval-reset-order-fa9f565d633a

Best regards,
--  
Rahul Kumar Rai <learn.rahul.rai@gmail.com>


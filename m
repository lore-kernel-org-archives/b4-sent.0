From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: Luca Coelho <luciano.coelho@intel.com>, 
 =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2 0/4] drm/i915/psr: Fix Wa_16025596647 teardown, worker,
 and WA guard
Date: Sun, 20 Dec 2026 09:18:51 +0800
Message-Id: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729531; l=1862;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=Joh1YlKXMUm5Cp/nW6QMyuv1E2P4Og+Kwa38s2BYc0Q=;
 b=jCwvbemTo7A3m4CJFhlOAigvQ02XmHimJdrMoJ+Cg6teh4liPxgFbI6ILkywZAEYwHMj+LFxI
 qCJ85cFrleqCIOjySava80MRADwCA5DddoJkE5vxNNMGZ9oDUgHH4n+
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Re-enabling INTEL_DISPLAY_WA_16025596647 (which was broken by an
accidental && in commit bbcf7efbd1b6 ("drm/i915/display: convert W/As in
intel_psr.c to new framework")) re-exposes several latent bugs in the
Wa_16025596647 helpers in intel_psr.c:

1. display->psr_dc5_dc6_wa_work is scheduled on system_wq during DC state
   transitions (including driver teardown) but never cancelled/disabled
   before intel_mode_config_cleanup() and kfree(display), causing a UAF.
2. psr_dc5_dc6_wa_work() checks !intel_dp->psr.pkg_c_latency_used before
   calling intel_psr_apply_underrun_on_idle_wa_locked(), which returns
   early when !pkg_c_latency_used, making the worker a no-op.
3. intel_psr_notify_pipe_change() only updates BIT(crtc->pipe) instead of
   intel_crtc_joined_pipe_mask(), leaking joiner secondary pipe bits, and
   has a dead (!enable && !intel_dp->psr.active_non_psr_pipes) check.

Fix all three latent bugs first so the series remains bisectable, then
fix the logical operator in INTEL_DISPLAY_WA_16025596647 from && to ||.

v2:
- Expand from a single patch into a 4-patch series addressing all latent
  Wa_16025596647 bugs flagged by Sashiko AI review before re-enabling
  INTEL_DISPLAY_WA_16025596647.

Qianyou Wu (4):
  drm/i915/psr: Disable psr_dc5_dc6_wa_work on driver removal
  drm/i915/psr: Fix inverted pkg_c_latency_used check in
    psr_dc5_dc6_wa_work()
  drm/i915/psr: Fix pipe mask and transition check in
    intel_psr_notify_pipe_change()
  drm/i915/wa: Fix logical operator for Wa_16025596647

 .../drm/i915/display/intel_display_driver.c   |  5 ++++
 .../gpu/drm/i915/display/intel_display_wa.c   |  2 +-
 drivers/gpu/drm/i915/display/intel_psr.c      | 30 ++++++++++++++++---
 drivers/gpu/drm/i915/display/intel_psr.h      |  1 +
 4 files changed, 33 insertions(+), 5 deletions(-)

-- 
2.56.1



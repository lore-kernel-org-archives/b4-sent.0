From: "David R. Hedges" <linuxdev844@thelittleman.net>
Subject: [PATCH v2 0/6] drm/nouveau: GSP DP control call fixes and three
 KMS fixes
Date: Tue, 29 Dec 2026 14:20:09 -0600
Message-Id: <20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NzQ6CMBCEX4Xs2TW0/Ikn38NwALrIGmxJWxoN4
 d0tePf4ZeabWcGRZXJwTVawFNix0RHkKYF+bPWDkFVkkKkshUgz1GYJ1C6oZhz4TQ5zKvJKllU
 9iAyiNls6gmjdmx+7pXtS7/edvTGy88Z+js8g9t6f+SAwxUsth7xTWVH16uZHmtj7iV6tPmvy0
 Gzb9gWKZI2ByQAAAA==
X-Change-ID: 20261103-nouveau-dp-fixes-4e5472679f13
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dave Airlie <airlied@redhat.com>, Ben Skeggs <bskeggs@nvidia.com>, 
 Lyude Paul <lyude.paul@maintainer.cc>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, 
 "David R. Hedges" <linuxdev844@thelittleman.net>, stable@vger.kernel.org, 
 sashiko-bot <sashiko-bot@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798575663; l=5488;
 i=linuxdev844@thelittleman.net; s=20261103; h=from:subject:message-id;
 bh=ETY3hDopAEqSQQCsTa9Pl1xeEcuYHN8mjOQDiVXzYnw=;
 b=Sh8Y+q1FtXXSCubkyUrdcyvsJSSOR9+cl9YA2W6Se9IZS/8XK9gB5pDzPsVgy0S8m58M5nELe
 QB8M/4aiZG2B8cOyaLAOCtemZQgxaMDsskNU+A2n+mdPh0dGMSoLyv+
X-Developer-Key: i=linuxdev844@thelittleman.net; a=ed25519;
 pk=Cynzuei/w0GLdh3LuNJdvH7aaszLrHSxY5UyujS7l+g=
X-Endpoint-Received: by B4 Relay for linuxdev844@thelittleman.net/20261103 with auth_id=1397
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These turned up while debugging a DP monitor on a GA102 (GSP-RM
570.144) that stays dark after DPMS off [1].  The fix for that is a
separate series for drm-misc-next, based on this one.  These six
don't depend on it, or on each other:

 - 1: r535_gsp_rpc_rm_ctrl_push() reports success with a NULL reply
   when the reply it was waiting for goes missing.  That only happens
   after a WARN in r535_gsp_msgq_recv(); found by reading the code.
 - 2: r535_dp_aux_xfer() has, since v6.12, passed RM's reply fields up
   as a completed AUX transaction even when RM failed the call.  With
   Ubuntu's 7.3 kernel this machine logs bursts of 40-50 such failures
   each time the monitor fails to come back from DPMS off.
 - 3: r535_dp_train_target() dereferences a NULL reply after a GSP RPC
   timeout.  Seen once, turning a display engine hang into an oops.
 - 4: a modeset after a probe that left display_info.bpc at 0 drives
   the output at 0 bpc, which on DP trips the WARN in
   nv50_sor_dp_watermark_sst().  Seen with Ubuntu's 7.3 kernel.
 - 5: since v6.2, an HPD event that arrives while the HPD worker is
   already pending for the connector is dropped, so an unplug that
   follows an IRQ_HPD can go unnoticed.  Reported by Sashiko in its
   review of v1.
 - 6: since v6.2, a plug or unplug event pending together with an
   IRQ_HPD, including the sink count changes nouveau_dp_irq() reports
   that way, skips connector detection.  Found by reading the code; I
   have nothing that changes its sink count to test it with.

Testing, on the GA102 above with Ubuntu's 7.3.0-9-generic kernel and
nouveau built from v7.3 plus v1 of this series and the drm-misc-next
one:

 - the DPMS, cable replug, S3 suspend/resume and power button tests
   described in the other series, with drm.debug=0x106, and five days
   of normal use: no WARNs, oopses or display engine hangs.  The only
   GSP errors were AUXCH_CTRL failures (0x65) while the monitor was
   switched off, and those now reach the DP helpers as errors ("Too
   many retries, giving up. First error: -22") rather than as
   completed transfers.
 - 1, 3, 5 and 6 deal with conditions I can't reproduce on demand, and
   the 0-bpc race 4 fixes didn't recur.  Nothing here has an eDP or
   LVDS panel, so 4's 6 bpc fallback for those is untested.

v2, built the same way on 7.3.0-11-generic with v2 of both series,
ran for twelve days of normal use with drm.debug=0x106, through 22
DPMS wakes and three S3 suspend/resume cycles, and then through the
other series' power button, cable replug, S3 and mode change tests
again: no WARNs, oopses or display engine hangs.  The only GSP errors
were again AUXCH_CTRL failures while the monitor was switched off,
and one failed DP_CTRL (0x25), training the link after a resume with
the monitor still off.

Both series build with W=1 on drm-misc-fixes (this one) and on
drm-misc-next (both), at every commit, with no new W=1 or sparse
warnings.  checkpatch --strict only points out RM's camel-case
replyType field.

This series was developed with the help of Claude Code (Claude Opus
5.5).  It analysed the kernel logs, read the nouveau, DRM and NVIDIA
open-gpu-kernel-modules sources, drafted the patches and changelogs,
and ran the build and checkpatch checks.  Sashiko reviewed v1.  I
provided evidence and direction, reviewed changes, and ran the
hardware tests.

[1] https://gitlab.freedesktop.org/drm/nouveau/-/work_items/515

---
Changes in v2:
- 4: fall back to 6 bpc on eDP and LVDS, as
  nouveau_connector_detect_depth() would, instead of 8 bpc everywhere
  (Sashiko).
- New patch 5: don't drop HPD events while the HPD worker is pending
  (reported by Sashiko).
- Drop the Assisted-by: trailers, which kernel process no longer uses;
  the tool use is described above.
- Rebased onto drm-misc-fixes as of v7.4-rc1.
- Link to v1: https://patch.msgid.link/20261103-nouveau-dp-fixes-v1-0-892f4bd357cd@thelittleman.net

To: Lyude Paul <lyude.paul@maintainer.cc>
To: Danilo Krummrich <dakr@kernel.org>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Dave Airlie <airlied@redhat.com>
Cc: dri-devel@lists.freedesktop.org
Cc: nouveau@lists.freedesktop.org
Cc: linux-kernel@vger.kernel.org
Cc: Lyude Paul <lyude@redhat.com>

---
David R. Hedges (6):
      drm/nouveau/gsp: fail control calls whose reply went missing
      drm/nouveau/gsp: don't report failed DP AUX transfers as completed
      drm/nouveau/gsp: don't dereference a failed DP_CTRL reply
      drm/nouveau/kms/nv50-: don't drive outputs at 0 bpc
      drm/nouveau: don't drop HPD events while the HPD worker is pending
      drm/nouveau: don't let an IRQ_HPD hide a plug or unplug event

 drivers/gpu/drm/nouveau/dispnv50/disp.c            | 25 ++++++++++++++++++++--
 drivers/gpu/drm/nouveau/nouveau_connector.c        |  2 +-
 drivers/gpu/drm/nouveau/nouveau_display.c          |  7 +++++-
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/ctrl.c |  3 +++
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c | 11 ++++++----
 5 files changed, 40 insertions(+), 8 deletions(-)
---
base-commit: 02f79240cc07b436ce79e352ccbfdf80eb0396c3
change-id: 20261103-nouveau-dp-fixes-4e5472679f13

Best regards,
--  
David R. Hedges <linuxdev844@thelittleman.net>


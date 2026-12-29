From: "David R. Hedges" <linuxdev844@thelittleman.net>
Subject: [PATCH v2 0/6] drm/nouveau: recover DP links the sink drops after
 waking
Date: Tue, 29 Dec 2026 14:36:25 -0600
Message-Id: <20261229-nouveau-dp-relink-v2-0-7dd29fe01bb8@thelittleman.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Q20rEMBCGX6Xk2kgyTdu0iPgeshc5TG3cbboma
 VGWvrtp1gtB8PKH//DN3EjE4DCSobqRgJuLbvFZwENFzKT8G1JnsybAoOWc1dQv64ZqpfZKA16
 cP1PZG2nl2AqhOMm5a8DRfZbO19Ndx1W/o0lH0Y8j4Meax9LdRmaMUZWxoXoqWwD9763SSDegj
 GorTcc6oWyPL2nKECldcFb+0WN6Pvq1ikjNMs8uDVWDum55bVojOz1qIXK86RppGXCFCLIG1gJ
 ocrBOLqYlfJV3bLyg/XP5xjNOhygz0MhRqj845LTv+zdM6y/sZQEAAA==
X-Change-ID: 20261103-nouveau-dp-relink-89c8d8f644a1
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@intel.com>, Ben Skeggs <bskeggs@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Fr=C3=A9d=C3=A9ric_Mah=C3=A9?= <frederic.mahe@cirad.fr>, 
 stable@vger.kernel.org, sashiko-bot <sashiko-bot@kernel.org>, 
 "David R. Hedges" <linuxdev844@thelittleman.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798576588; l=12213;
 i=linuxdev844@thelittleman.net; s=20261103; h=from:subject:message-id;
 bh=PWe0X96E6OKfTF+LIsaNDVQcGoW6GTo346KXK5YY/X4=;
 b=HZwOpI3yll5Kz+tp2M6dfk44xGGVQM10MI6WbeBp+Tg+B1NxowPA+zPPNBiK0JEvfBuwKgGRU
 b7Ll/EKXsrRCWD2iWZ4gid3zuRTiAGT4w+UwnbEFNVsidzAWhwROwae
X-Developer-Key: i=linuxdev844@thelittleman.net; a=ed25519;
 pk=Cynzuei/w0GLdh3LuNJdvH7aaszLrHSxY5UyujS7l+g=
X-Endpoint-Received: by B4 Relay for linuxdev844@thelittleman.net/20261103 with auth_id=1397
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With nouveau on a GA102 (GSP-RM 570.144) driving an IGM L28TN4K at
3840x2160@60 over DP, the monitor shows "No input signal" after DPMS
off/on, after S3 resume and after a cable replug, and stays dark until
the cable has been replugged, often several times [1].  The
proprietary driver doesn't have the problem.

drm.debug shows the same sequence every time:

 - the wake modeset trains the link at 4 x HBR2 without error;
 - about 2s later the monitor raises IRQ_HPD, with its link status
   reporting all lanes locked and aligned and the sink in sync;
 - about 2s after that it drops HPD for under a second and reasserts
   it;
 - nouveau reports a disconnect and a reconnect, mutter sees the same
   monitor and mode and doesn't modeset, and nothing trains the link
   again.

Whenever the IRQ_HPD arrived before link training instead, the picture
came up.  The monitor apparently needs the link trained after it has
finished waking, and drops HPD to ask for that.  NVIDIA's DisplayPort
library retrains the link on every long HPD pulse from a connected SST
sink (notifyLongPulseInternal() calls assessLink()), which would
explain why the proprietary driver copes.

Getting there takes several changes:

 - 5 makes the IRQ_HPD link check work on nv50+ again.  It has done
   nothing since v6.7: the DP encoder it relies on is cached before the
   encoder is attached to the connector, so the cached pointer is
   always NULL.
 - Retraining an active link in place, which that link check then
   does, isn't safe on GSP-RM.  NVIDIA's library wraps it in SOR flush
   mode, which nouveau doesn't implement, and an in-place retrain here
   left artefacts and hung the display engine at the next modeset.  4
   makes GSP-RM restart a lost link with a full modeset instead, using
   drm_atomic_helper_reset_crtc(), as i915 does.  Without GSP-RM, links
   are still retrained in place.
 - 6 restarts the link the same way when a DP sink reasserts HPD while
   its CRTC is still active, since userspace won't modeset if nothing
   about the display has changed.  This is what brings the monitor
   back.  In case a sink drops HPD every time its link is trained,
   restarts stop after five in quick succession.
 - 2 and 3 deal with a sink whose capabilities have dropped below what
   the mode needs, or are unknown because it stopped answering AUX.
   Switched on with its power button, this monitor first advertises
   DPCD 1.1 and HBR only, and while switched off it keeps HPD asserted
   without answering AUX.  Enabling the output in either state hung the
   display engine.  2 rejects modesets the link can't carry.  3 handles
   a plain DPMS on, which mustn't fail atomic check, by leaving the SOR
   detached, setting link-status to BAD and sending a hotplug event.
 - 1 is a fix for an older problem that Sashiko found in this code in
   its review of v1: nouveau_display_fini() leaves the DP IRQ work
   running, which can then outlive suspend and, on unload, the
   encoders it uses.

2-4 have to go in no later than 5.  Only 1 is tagged for stable.  5 has
Fixes: tags, as it fixes a regression, but it switches on code that
hasn't run since v6.7 (and, for the MST atomic check, ever), so I'd
rather it wasn't backported until it has been in a release.

This is based on drm-misc-next plus v2 of "drm/nouveau: GSP DP control
call fixes and three KMS fixes" [2], which is meant for
drm-misc-fixes.  6 builds on the last patch there.

I'd welcome opinions on:

 - 6 restarts the link on every long HPD pulse while the CRTC is
   active, without consulting the link status, because here the link
   status looks fine throughout.  Is that acceptable for all sinks, or
   would you rather have it behind a quirk?
 - 3 leaves the head running with no SOR attached when there is
   nothing to train.  That avoided the hang here, with and without
   GSP-RM, but the head produces no vblanks in that state, so every
   commit waits out the 2s window timeout ("wndw-0: timeout") until
   the sink is back.  Is there a better way to park the head, and is
   this safe on every display generation?
 - mutter doesn't read link-status.  It recovers here because the probe
   drops the modes the link can't carry and it gets a hotplug event;
   with a sink whose mode list doesn't change, it would stay dark until
   the next hotplug.  Like i915, nouveau never sets link-status back to
   GOOD itself, so a link that 4 or 6 restarts successfully after an
   earlier failure stays BAD until userspace commits GOOD.

Testing of v1, on the GA102 above with Ubuntu's 7.3.0-9-generic kernel
and nouveau built from v7.3 plus this series and [2], with
drm.debug=0x106:

 - DPMS off/on, cable unplug/replug, and suspend/resume (S3): the
   monitor goes through the IRQ_HPD and HPD sequence above, and the
   picture comes back four to five seconds after the wake, replug or
   resume, once the link has been restarted;
 - power button off/on: the restart is rejected, as the monitor first
   advertises 4 x HBR only; link-status goes BAD, mutter switches to a
   lower mode, and about two seconds later it's back at 3840x2160@60;
 - monitor switched off with its power button, screen blanked and then
   woken while it was still off: the DPMS on succeeds with the output
   left detached and link-status BAD, nothing hangs, and the picture
   comes back as above once the monitor is switched on;
 - resolution and refresh rate changes before and after a recovery
   work;
 - none of this logged a warning, a display engine hang or a failed
   link restart, and the restart limit was never reached.

Testing of v2, built the same way on 7.3.0-11-generic, with
drm.debug=0x106, over twelve days of normal use and then the tests
above again:

 - 22 DPMS wakes and three S3 resumes: each time, the monitor raised
   IRQ_HPD, dropped HPD for 0.65s about 3.7s after the wake, and the
   link was restarted 4.3 to 4.5s after the wake; the picture came
   back every time without touching the cable.  A cable replug went
   the same way;
 - power button off/on, and the monitor switched off when the screen
   wakes: as for v1, with link-status now set by the HPD worker when
   the restart fails atomic check (4);
 - monitor switched off across S3: the resume completes, training the
   link fails while the monitor is off, GNOME turns the output off
   once it finds the monitor disconnected, and switching the monitor
   on brings the picture back as for a replug.  HPD was already low
   at the resume, which leaves the link rates nouveau had cached, so
   the restored state passed atomic check even without 2's v2
   change; I haven't reproduced the resume case that change is for;
 - resolution and refresh rate changes work;
 - nothing logged a warning, a display engine hang or a failed link
   restart, and the restart limit was never reached.  The only GSP
   errors were failed AUX transfers and one failed link training,
   while the monitor was switched off.

With GSP-RM disabled (nouveau.config=NvGspRm=0), which runs the GA102's
display through nvkm's own code, everything above apart from suspend
behaves the same.  Suspend hangs that way on this machine whether or
not this series is applied (screen off, the system still running but
unresponsive; tried with the series on 7.3.0-9 and with Ubuntu's
nouveau on 7.3.0-10), so it wasn't tested without GSP-RM.

Both series build with W=1 on drm-misc-next at every commit, with no
new W=1 or sparse warnings.  checkpatch --strict is clean.

Frédéric Mahé tested parts of v1 on a Quadro 600 (GF108, without
GSP-RM) [3]: a user-defined mode the link couldn't carry, and a mode
set on a forced-on connector whose sink didn't answer AUX, crashed
the kernel with a divide error in nv50_disp_super_2_2_dp() without
the series, and failed atomic check with it; DPMS off/on still
worked.

Not tested: other GPUs that predate GSP-RM, although running the
GA102 without GSP-RM covers the same display code, except for the
in-place retrain on link loss, which this monitor never triggered;
MST hubs (5 enables drm_dp_mst_root_conn_atomic_check() for
MST-capable ports); DP on a PIOR; DP++ ports with HDMI or DVI
adapters; audio; and eDP.

This series was developed with the help of Claude Code (Claude Opus
5.5).  It analysed the kernel logs, read the nouveau, DRM and NVIDIA
open-gpu-kernel-modules sources, drafted the patches and changelogs,
and ran the build and checkpatch checks.  Sashiko reviewed v1.  I
provided evidence and direction, reviewed changes, and ran the
hardware tests described here.

[1] https://gitlab.freedesktop.org/drm/nouveau/-/work_items/515
[2] https://lore.kernel.org/all/20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net/
[3] https://lore.kernel.org/all/20261123163407.637423-1-frederic.mahe@cirad.fr/

---
Changes in v2:
- New patch 1: cancel the DP IRQ work in nouveau_display_fini()
  (reported by Sashiko).
- 2: don't reject drm_atomic_helper_resume() restoring the state saved
  on suspend, which would leave every output dark (Sashiko).  Mention
  the divide error Frédéric Mahé hit without GSP-RM, and add his
  Tested-by for v1, which that change doesn't affect [3].
- 3: don't enable audio on an output left detached; nouveau_dp_train()
  clears dp.lt.nr before it starts; cancel the link-status work when a
  later enable trains the link, and on suspend and unload (Sashiko).
- 4: when a restart fails atomic check, set link-status under the
  connection mutex before sending the hotplug event, instead of from
  the work item, so userspace can't see the HPD worker's event first
  (Sashiko).
- 5: cache DP encoders on PIORs too (Sashiko).
- 6: only restart a link driven by the connector's DP encoder, to a
  sink still detected as DP, as reset_crtc() doesn't reroute a DP++
  connector whose sink changed type (Sashiko).
- Rebased onto current drm-misc-next and v2 of [2]; drop the
- Link to v1: https://patch.msgid.link/20261103-nouveau-dp-relink-v1-0-7ee88c7f1e8a@thelittleman.net

To: Lyude Paul <lyude@redhat.com>
To: Danilo Krummrich <dakr@kernel.org>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Jani Nikula <jani.nikula@intel.com>
Cc: dri-devel@lists.freedesktop.org
Cc: nouveau@lists.freedesktop.org
Cc: linux-kernel@vger.kernel.org
Assisted-by: trailers, which kernel process no longer uses.

---
David R. Hedges (6):
      drm/nouveau: cancel the DP IRQ work when the display is shut down
      drm/nouveau/kms/nv50-: reject DP modesets the link can't carry
      drm/nouveau/kms/nv50-: don't enable a DP output with no trained link
      drm/nouveau/dp: restart lost links with a modeset on GSP-RM
      drm/nouveau/kms: cache the DP encoder after it has been attached
      drm/nouveau/dp: restart an active link when the sink reasserts HPD

 drivers/gpu/drm/nouveau/dispnv50/disp.c     |  46 ++++++++--
 drivers/gpu/drm/nouveau/nouveau_connector.c |  20 ++++-
 drivers/gpu/drm/nouveau/nouveau_connector.h |   6 ++
 drivers/gpu/drm/nouveau/nouveau_display.c   | 135 +++++++++++++++++++++++++++-
 drivers/gpu/drm/nouveau/nouveau_dp.c        |  35 ++++++--
 drivers/gpu/drm/nouveau/nouveau_encoder.h   |   4 +-
 6 files changed, 228 insertions(+), 18 deletions(-)
---
base-commit: 5eb3613c6c87bfb44d8c5758d021aee28320622b
change-id: 20261103-nouveau-dp-relink-89c8d8f644a1
prerequisite-message-id: <20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net>
prerequisite-patch-id: 2979d80699fb4b68d7465019ec928fd7bd47dac9
prerequisite-patch-id: 1389b4709a500702ced0d91bec6f9ec74d42f0c7
prerequisite-patch-id: 4b7b0a68f43fec590886ef8bc4588a8cd472cdf9
prerequisite-patch-id: dd039462c6cc34598862bd10bb1e7efc03a90fba
prerequisite-patch-id: 86d3e9cb2198f02c0480058ecb6c2822390af5a7
prerequisite-patch-id: ca7799aa8843800d1d9d1649ca75cc04e6c3266a

Best regards,
--  
David R. Hedges <linuxdev844@thelittleman.net>


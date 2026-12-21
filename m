From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [PATCH 0/8] busybox: fix 8 CVEs
Date: Mon, 21 Dec 2026 13:09:54 +0000
Message-Id: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACIlKWsC/yXMQQ5AMBBA0avIrDXRSTSNq4hFW4OxQDoIEXdXL
 N/i/wuEIpNAlV0QaWfheUrQeQZhcFNPittkwAKNRtTKb3L6+VBhJ1FdadG1zhhrLaRkidTx8e3
 q5rdsfqSwvg+47wfpy1FTcAAAAA==
X-Change-ID: 20261221-busybox-cves-f582ada66888
To: openembedded-core@lists.openembedded.org
Cc: Yoann Congal <yoann.congal@smile.fr>, 
 Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797858603; l=2429;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=Om4In/1e+adG5ST+VEcju5YDmcTmynjqSTbAqZNEIP0=;
 b=3KEXB44oeIpq3p/REVgFPZbxafuPsDo6N3E7ygaD8nxb5mpJF5vqiaK5yCLcNpgSSOML2IDAf
 1InlYSWMVlLAyYL00Rq1Tap1ld/wCw0Z1lmioBwOWUubEoYgMHaNu3u
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport the upstream fixes for 8 busybox CVEs:

  busybox: fix CVE-2026-88830
  busybox: fix CVE-2026-88832
  busybox: fix CVE-2026-88839
  busybox: fix CVE-2026-108119
  busybox: fix CVE-2026-88831
  busybox: fix CVE-2026-88840
  busybox: fix CVE-2026-124742
  busybox: fix CVE-2026-88834

All fixes are on busybox master after the 1_38_0 tag, so 1.38.0 is
affected. Each commit links the upstream fix and public references
mapping the CVE to it (CVE record, Red Hat, Debian, NixOS).

Only CVE-2026-124742's CVE record lists its fix commit. For the
others, Red Hat (the CNA) only links its Bugzilla reports, which
name the faulty code, e.g. the xzalloc(2*pa+1) call in
pstm_montgomery_reduce() or the stale *end pointer in tokenize().
Each CVE was mapped by checking that the upstream commit changes
exactly that code and that 1.38.0 contains it. Debian (bug #1151048
and others) and the NixOS security tracker publish the same
mappings.

I have send an email to secalert@redhat.com and nvd@nist.gov to add
the missing patch entries in CVE information.

Best regards,
Daniel

AI-Generated: Uses Kiro (commit message only)
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Daniel Turull (8):
      busybox: fix CVE-2026-88830
      busybox: fix CVE-2026-88832
      busybox: fix CVE-2026-88839
      busybox: fix CVE-2026-108119
      busybox: fix CVE-2026-88831
      busybox: fix CVE-2026-88840
      busybox: fix CVE-2026-124742
      busybox: fix CVE-2026-88834

 .../busybox/busybox/CVE-2026-108119-01.patch       |  32 ++++
 .../busybox/busybox/CVE-2026-108119-02.patch       | 171 ++++++++++++++++++++
 .../busybox/busybox/CVE-2026-124742.patch          | 172 +++++++++++++++++++++
 .../busybox/busybox/CVE-2026-88830.patch           |  59 +++++++
 .../busybox/busybox/CVE-2026-88831.patch           | 138 +++++++++++++++++
 .../busybox/busybox/CVE-2026-88832.patch           |  52 +++++++
 .../busybox/busybox/CVE-2026-88834.patch           |  56 +++++++
 .../busybox/busybox/CVE-2026-88839.patch           |  34 ++++
 .../busybox/busybox/CVE-2026-88840.patch           |  39 +++++
 meta/recipes-core/busybox/busybox_1.38.0.bb        |   9 ++
 10 files changed, 762 insertions(+)
---
base-commit: a4c1f0e6f2a7db99eed89de01cf3cdd27ab48722
change-id: 20261221-busybox-cves-f582ada66888

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>


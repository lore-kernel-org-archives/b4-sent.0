From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Subject: [PATCH v2 0/2] usb: typec: mux: ps883x: Fix firmware-configured
 probe and cleanup
Date: Tue, 22 Dec 2026 20:05:14 +0100
Message-Id: <20261222-ps883x_probe_cleanup-v2-0-170db63202e2@oldschoolsolutions.biz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOWwqDMBREtyL5bkoeqKFf3YeIRL2pgeANuSq24
 t6buoF+noE5MwcjSB6IPYqDJdg8eZwzqFvBhsnOL+B+zMyUUJVUUvNIxui9iwl76IYAdl4jt9r
 0QtS1Kp1juRoTOL9f2qbNPHlaML2vlU3+0j/CTXLBjR5d7SpZOmueGEYaJsRAGNYlv6R77z+sP
 c/zC7p+mIbFAAAA
X-Change-ID: 20261213-ps883x_probe_cleanup-a38b007725ff
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, 
 =?utf-8?q?Ram=C3=B3n_Jes=C3=BAs_Miranda_Hern=C3=A1ndez?= <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797966324; l=2464;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=uagM4khQptrE+K8FKdeONgCZd6h25Kz9Vl1/FYmpazY=;
 b=WVvD9KBXg4Qt5YQcQ6gWj6yEEJFUffXBErsfeI8okxEQaygOV96aAf1v2sO286+mFLShFdC6n
 Fpi4pbRCotxBrFhta8lP7muhjxzryNW9rt/QGRU03O5k0MKBgLpOjlT
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for ps883x regressions introduced by the change that powers
the retimer off when not in use:

commit b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer off when not in use")

Patch 1: ps883x_retimer_probe() skips the reset sequence when the
firmware has already configured the retimer, but that change added an
unconditional ps883x_reset() right after that check. When ps883x is
loaded as a module after booting from a USB device on a Type-C port,
this powers the retimer off and drops the link. Only power the retimer
off at the end of probe if it was not already configured.

Ramon Jesus Miranda found that v1 regresses idle power on the Surface
Pro 11: its UEFI leaves CONN_STATUS_0_CONNECTION_PRESENT set on both
retimers with nothing plugged in. The Type-C controller then only
reports TYPEC_ORIENTATION_NONE for these ports and no mode switch
follows, so the retimers stayed powered until the first plug/unplug.
v2 initializes the cached orientation from CONN_STATUS_0 for a
firmware-configured retimer and puts the retimer in reset when the
orientation changes to TYPEC_ORIENTATION_NONE.

Patch 2: since that change, the probe error path and remove() still
disable the supplies unconditionally, so they disable them a second time
if the retimer is already powered off, which triggers "unbalanced
disables" warnings from the regulator core.

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
Changes in v2:
- Rebased on next-20261221
- Patch 1: initialize the orientation from CONN_STATUS_0 when probe
  skips the reset, and power the retimer off on TYPEC_ORIENTATION_NONE,
  so firmware-configured empty ports no longer stay powered (Ramon)
- Patch 1: dropped Tested-by (Ramon), Reviewed-by (Konrad) and Acked-by
  (Heikki), as the logic changed
- Patch 2: unchanged, picked up trailers
- Link to v1: https://lore.kernel.org/r/20261213-ps883x_probe_cleanup-v1-0-83df7f615fa8@oldschoolsolutions.biz

---
Jens Glathe (2):
      usb: typec: mux: ps883x: Don't reset a retimer configured by firmware
      usb: typec: mux: ps883x: Fix unbalanced regulator disable on cleanup

 drivers/usb/typec/mux/ps883x.c | 30 ++++++++++++++++++++++++------
 1 file changed, 24 insertions(+), 6 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261213-ps883x_probe_cleanup-a38b007725ff

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>


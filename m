From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Subject: [PATCH 0/2] usb: typec: mux: ps883x: Fix firmware-configured probe
 and cleanup
Date: Sun, 13 Dec 2026 17:05:58 +0100
Message-Id: <20261213-ps883x_probe_cleanup-v1-0-83df7f615fa8@oldschoolsolutions.biz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqAIBBA4avErBP8oZSuEiFmYw2EiVIE0d2Tl
 t/ivQcKZsICQ/NAxosKHbFCtA34zcUVGS3VILnshRSKpWKMum3Kx4zW7+jimZhTZuZca9mFADV
 NGQPd/3ac3vcD7zNS0GYAAAA=
X-Change-ID: 20261213-ps883x_probe_cleanup-a38b007725ff
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, 
 =?utf-8?q?Ram=C3=B3n_Jes=C3=BAs_Miranda_Hern=C3=A1ndez?= <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797177974; l=2232;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=2o0voGAhYtyus6XICNilCA4AOJMTZv5wfGoMK+4VdMw=;
 b=ZGSZW7kr3jdccFCOse2ArSF9XYSC2raUj0/UIxVmf6xk/1u3sZXY+f33SR+DfS8W3WgQEd86q
 yAOAYDuSrotD1sdT92ULxsH+3zNb+cOQmrvhGHppzdpdK119fiOKHjh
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
this powers the retimer off and drops the link. Dmitry Baryshkov raised
this concern on Ramon Jesus Miranda's "Clear the connection status after
power-up" patch [1]. Only power the retimer off at the end of probe if
it was not already configured.

Ramon Jesus Miranda verified patch 1 on a Surface Pro 11 with ps883x
built as a module and a 10 Gbps USB 3 SSD attached from firmware:
without the patch the SSD disconnects when ps883x probes; with it the
retimer stays powered and the SSD stays connected in either orientation.

Patch 2: since that change, the probe error path and remove() still
disable the supplies unconditionally, so they disable them a second time
if the retimer is already powered off, which triggers "unbalanced
disables" warnings from the regulator core.

It has been tested by unbinding the driver on an unused type-c port
on the Lenovo T14s Gen6.

Both patches are independent of the pending "add VDDIO stabilizing delay
on power-up" fix [2] and apply cleanly on top of it.

[1]: https://lore.kernel.org/all/apgwxjb3l3wx6uxuk5srr3bvhtw4or5x6jjdxqz4neelf5yv27@p2gpmlbvat3q/
[2]: https://lore.kernel.org/all/20261212-ps883x_vddio_delay-v1-1-95b2f8c7814f@oldschoolsolutions.biz/

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
Jens Glathe (2):
      usb: typec: mux: ps883x: Don't reset a retimer configured by firmware
      usb: typec: mux: ps883x: Fix unbalanced regulator disable on cleanup

 drivers/usb/typec/mux/ps883x.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-ps883x_probe_cleanup-a38b007725ff

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>


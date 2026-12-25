From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 26 Dec 2026 00:24:37 +0100
Subject: [PATCH RFC 6/6] doc: rockchip: Document the download key options
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-rockchip-download-key-v1-6-8820397a9455@pardini.net>
References: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
In-Reply-To: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2589; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=0wIqbt+e7nT9Rl1BFtAQ8KAfRcTdjmNXHwBhrQ6oxFQ=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvszmTfIFRlqCa8Us0jbwvHFDRbZuIr/Z4Vx6
 8SD/PJdmbeJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MwAKCRA7Xj/jnsft
 6WCbB/9iPGh39VhA0rDXfe7hfGW772XrFjWjXgadDdLJ2sB5DCd58/oFuwnmkOlCbgBAk+GyDmp
 KLYp0YvTgyeeERsd39lRBWPqTBC+aOfwSlOfWz6EsO/Sobpd1ZzcNqzaph64Yw7xSnkJm5IHU9/
 A2gz03WO8kFQIO2c3gfr4GzfNdSTEbajIOZKu1DBT/vaEUGHNEjqWNiqNsTX617s8TLBKZwlEun
 JG1S8OtOWGOU9NNCIMJrLr4pj7iEeuZbvEE4/4V9tMC32TTgNyczEWKysNXupmXCeQsr/3CAYCw
 25L/VowRatrvzaPPePtaQg4LBWtsYrat3EaoU/2ELd2jQT1x
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe how the download key enters MaskROM mode, the recovery-button
in /options/u-boot, the SARADC Kconfig options, the ums and rockusb
actions and the reset to MaskROM mode on hang.

Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 doc/board/rockchip/rockchip.rst | 41 +++++++++++++++++++++++++++++++++++++++++
 1 file changed, 41 insertions(+)

diff --git a/doc/board/rockchip/rockchip.rst b/doc/board/rockchip/rockchip.rst
index dd53a651c62..5a8c918a347 100644
--- a/doc/board/rockchip/rockchip.rst
+++ b/doc/board/rockchip/rockchip.rst
@@ -357,6 +357,47 @@ cannot locate any boot firmware and falls back into Mask ROM mode:
 * NAND: connect pin 8 and 9 of the NAND flash with a needle.
 * eMMC: connect the clock line to ground.
 
+Download key
+^^^^^^^^^^^^
+
+When U-Boot proper finds the download (recovery) key pressed at boot, it
+writes BOOT_BROM_DOWNLOAD to the boot mode register and resets. The first
+boot stage (e.g. the Rockchip DDR init blob) finds the flag and returns to
+the BootROM, which then enters MaskROM mode.
+
+By default the key is read from channel 1 of an ADC device named
+``saradc*``, and is pressed if the raw value is 0-30. A board can instead
+point at a button from its device tree, in its ``-u-boot.dtsi``:
+
+.. code-block:: dts
+
+        / {
+                options {
+                        u-boot {
+                                recovery-button = <&{/adc-keys/button-recovery}>;
+                        };
+                };
+        };
+
+or read the key from another SARADC channel, with a threshold that works
+for 10, 12 and 13-bit SARADCs, with ``CONFIG_ROCKCHIP_RECOVERY_ADC``,
+``CONFIG_ROCKCHIP_RECOVERY_ADC_CHANNEL`` and
+``CONFIG_ROCKCHIP_RECOVERY_ADC_MAX_MV``.
+
+Instead of resetting to MaskROM mode, the key can also export a block
+device over USB, with ``CONFIG_ROCKCHIP_RECOVERY_ACTION_UMS`` (``ums``) or
+``CONFIG_ROCKCHIP_RECOVERY_ACTION_ROCKUSB`` (``rockusb``, for rkdeveloptool)
+and the device in ``CONFIG_ROCKCHIP_RECOVERY_ACTION_ARGS`` (default
+``mmc 0``). The ``recovery-action`` (``bootrom``, ``ums`` or ``rockusb``)
+and ``recovery-action-args`` properties of ``/options/u-boot`` override
+these per board.
+
+With ``CONFIG_ROCKCHIP_HANG_TO_BROM`` and
+``CONFIG_SPL_ROCKCHIP_HANG_TO_BROM``, U-Boot proper and SPL also reset to
+MaskROM mode when they hang, e.g. when SPL cannot load the next stage.
+This gives low-level access to the board over USB after any failure, so it
+is disabled by default.
+
 Flashing
 --------
 

-- 
2.56.1


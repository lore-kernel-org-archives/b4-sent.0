From: =?utf-8?q?Kry=C5=A1tof_=C4=8Cern=C3=BD?= <cleverline1mc@gmail.com>
Date: Mon, 07 Dec 2026 15:16:09 +0100
Subject: [PATCH v2] iio: adc: mcp3422: Add the compatibles from the binding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-mcp3422-compatibles-v2-1-645a65968453@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKi/FmsC/22NywqDMBBFf0Vm3ZRkfFS68j+KizymOsUXiZUW8
 d8bddvNwIEz96wQyDMFuCcreFo48DhEwEsCttVDQ4JdZECJhVJYit5OaYYo7NhPembTURCykFn
 mlMmNthA/J09P/hyrj/rk8DYvsvM+tRsth3n03yO7qN07C/H8LSxKKOFcmadSa2PxVjW95u4aH
 ai3bfsBSORxgsgAAAA=
X-Change-ID: 20261128-mcp3422-compatibles-06044d1b5bac
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Angelo Compagnucci <angelo.compagnucci@gmail.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, Rob Herring <robh@kernel.org>, 
 Akinobu Mita <akinobu.mita@gmail.com>, Wolfram Sang <wsa@kernel.org>, 
 Javier Martinez Canillas <javierm@redhat.com>
Cc: linux-iio@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Kry=C5=A1tof_=C4=8Cern=C3=BD?= <cleverline1mc@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796652969; l=3085;
 i=cleverline1mc@gmail.com; s=20261121; h=from:subject:message-id;
 bh=LIK/tJcCxNycyiurWKJKJM6nXBQ5uUDPORAcyV9iESc=;
 b=na59KPJvGDef2QZIyCnentrxUN+3OK/NTlU9sj9UwkcvbPwpUkQV/p3AUK9NrNfPspfCx9EgQ
 o/fr90yEPzQC3NNvv4jg8RxpI1o687NW83Lh+uazo01cm0KwCzmcT7y
X-Developer-Key: i=cleverline1mc@gmail.com; a=ed25519;
 pk=2UEUVmQyfsiFZkNS7dkgFg0rUmhbcMIytM6NYhxFt/Y=
X-Endpoint-Received: by B4 Relay for cleverline1mc@gmail.com/20261121 with auth_id=1594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MCP342x binding, first iio/adc/mcp3422.txt and now
trivial-devices.yaml, documents the compatibles "microchip,mcp3421" to
"microchip,mcp3428", but the OF match table only has the undocumented
"mcp3422". A device described as the binding says still binds, because
the I2C core falls back to the I2C ID table, but its module is not
loaded automatically: since commit af503716ac14 ("i2c: core: report OF
style module alias for devices registered via OF"), the uevent of such
a device carries only the OF modalias, and none of the module aliases
match it.

Add the documented compatibles. Keep "mcp3422" so that device trees
using it keep loading the module.

Tested on a Raspberry Pi 4 B board with an MCP3422 described as
"microchip,mcp3422". Without this patch (on v6.12), the device's uevent
carries MODALIAS=of:Nmcp3422T(null)Cmicrochip,mcp3422, modprobe finds no
module for it and the module is not loaded; loading it by hand probes
the device. With this patch, the module is loaded at boot and the ADC
reads.

Fixes: af503716ac14 ("i2c: core: report OF style module alias for devices registered via OF")
Cc: stable@vger.kernel.org
Acked-by: Javier Martinez Canillas <javierm@redhat.com>
Signed-off-by: Kryštof Černý <cleverline1mc@gmail.com>
---
Thanks for feedback and sorry I forgot to signoff,
I was testing a new setup.

I added Cc: stable because module autoloading for the documented
compatibles has been broken since v4.17.
Please drop it if you don't think it qualifies.

Regarding the old compatible, I was not sure if it should be kept or
removed, I kept it to keep compatibility with old dtb, as it can be
removed easily any time in future.

An AI assistant (Claude) helped write the commit message, following the
commit-message, find-fixes and stable-tag skills from Sasha Levin's
agents branch (git://git.kernel.org/pub/scm/linux/kernel/git/sashal/linux.git
agents, d8d07dd58c62).
---
Changes in v2:
- Fixed missing sign off.
- Link to v1: https://patch.msgid.link/20261202-mcp3422-compatibles-v1-1-dd8530aabc27@gmail.com
---
 drivers/iio/adc/mcp3422.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/iio/adc/mcp3422.c b/drivers/iio/adc/mcp3422.c
index 36ba00edf3017..c24119bb41529 100644
--- a/drivers/iio/adc/mcp3422.c
+++ b/drivers/iio/adc/mcp3422.c
@@ -395,6 +395,14 @@ static const struct i2c_device_id mcp3422_id[] = {
 MODULE_DEVICE_TABLE(i2c, mcp3422_id);
 
 static const struct of_device_id mcp3422_of_match[] = {
+	{ .compatible = "microchip,mcp3421" },
+	{ .compatible = "microchip,mcp3422" },
+	{ .compatible = "microchip,mcp3423" },
+	{ .compatible = "microchip,mcp3424" },
+	{ .compatible = "microchip,mcp3425" },
+	{ .compatible = "microchip,mcp3426" },
+	{ .compatible = "microchip,mcp3427" },
+	{ .compatible = "microchip,mcp3428" },
 	{ .compatible = "mcp3422" },
 	{ }
 };

---
base-commit: 3dd8c790a7b7027abdd568e36db5e82ffaea7c77
change-id: 20261128-mcp3422-compatibles-06044d1b5bac

Best regards,
--  
Kryštof Černý <cleverline1mc@gmail.com>


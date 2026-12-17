From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Fri, 18 Dec 2026 03:14:52 +0900
Subject: [PATCH 2/2] memory: pl172: Remove child devices on driver unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-memory-remove-children-v1-2-5c248f734472@gmail.com>
References: <20261218-memory-remove-children-v1-0-5c248f734472@gmail.com>
In-Reply-To: <20261218-memory-remove-children-v1-0-5c248f734472@gmail.com>
To: Santosh Shilimkar <ssantosh@kernel.org>, 
 Krzysztof Kozlowski <krzk@kernel.org>
Cc: linux-kernel@vger.kernel.org, Minase Ray <nemu1.2500.o.o@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797531290; l=1892;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=xG3nQXEFRhNMpFdszFJ5k+cQzM1idAIhPgXovRAlBfU=;
 b=wfP1cbr1pNVrCT9sYfwhR4a+uRRgJqV6esIQvWGI0Mdqny4LJVW9HJZcB4OtJdB7XCkWBe7Yb
 dZW7cw+RqDpAH3Si6bZoPpramQHWlGy75mk3akSKFvXq/OqKpEgWZ7F
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver creates a device for everything connected to its chip
selects, but never removes them. After an unbind they stay bound to
their drivers, although the clocks of the memory controller are released
and the memory may no longer be accessible.

Remove the devices first. of_platform_depopulate() cannot be used,
because the devices come from the chip select subnodes and not from the
node of the controller.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message. Tested in User Mode Linux, where
ARM_AMBA was made selectable for the test, with emulated registers: the
children are now removed while the clocks are still enabled. Not tested
on hardware.

Fixes: 17c50b700c3b ("memory: add ARM PL172 MultiPort Memory Controller driver")
Cc: stable@vger.kernel.org # v6.12+
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/memory/pl172.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/memory/pl172.c b/drivers/memory/pl172.c
index e7490480e..3e8e7f891 100644
--- a/drivers/memory/pl172.c
+++ b/drivers/memory/pl172.c
@@ -266,6 +266,16 @@ static int pl172_probe(struct amba_device *adev, const struct amba_id *id)
 	return 0;
 }
 
+static void pl172_remove(struct amba_device *adev)
+{
+	/*
+	 * The devices were created from the chip select subnodes, so
+	 * of_platform_depopulate() would not find them.
+	 */
+	device_for_each_child_reverse(&adev->dev, NULL,
+				      of_platform_device_destroy);
+}
+
 static const struct amba_id pl172_ids[] = {
 	/*  PrimeCell MPMC PL172, EMC found on NXP LPC18xx and LPC43xx */
 	{
@@ -291,6 +301,7 @@ static struct amba_driver pl172_driver = {
 		.name	= "memory-pl172",
 	},
 	.probe		= pl172_probe,
+	.remove		= pl172_remove,
 	.id_table	= pl172_ids,
 };
 module_amba_driver(pl172_driver);

-- 
2.53.0


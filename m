From: Aurelie Fontaine <aurelie.fontaine@tdk.com>
Date: Mon, 07 Dec 2026 15:17:13 +0100
Subject: [PATCH 5/6] Documentation: ABI: testing: add ICT-1531x sysfs
 attribute for magnetic reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-iio-mag-ict1531x-v1-5-e64942d73e49@tdk.com>
References: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
In-Reply-To: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aurelie Fontaine <aurelie.fontaine@tdk.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796653037; l=1131;
 i=aurelie.fontaine@tdk.com; s=20261207; h=from:subject:message-id;
 bh=PacuGLByeEVxHvtfFSkmBpg1LhVZUbtfi9U08+rSddI=;
 b=FTIhC7S7tmsMlEjBoGSXfFtbBc/e8KSYnT6mu0MJgBt2tENY4eM4YUBTjN1ThJ+yBRmBcRot0
 NaYWHhb/oNlDwAad+2F9Wjad0YHHcbKkMsnBHrRUvZs/f7inqr9Lzpq
X-Developer-Key: i=aurelie.fontaine@tdk.com; a=ed25519;
 pk=pv0WyxZm5hYkO8AL1UtIgOYL7E6rg8MOBfqHD+5ItyM=
X-Endpoint-Received: by B4 Relay for aurelie.fontaine@tdk.com/20261207 with auth_id=1776
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add file documenting the TDK Invensense ICT-1531x non-standard api
named magnetic_reset to trigger a magnetic reset of the sensor.

Signed-off-by: Aurelie Fontaine <aurelie.fontaine@tdk.com>
---
 Documentation/ABI/testing/sysfs-bus-iio-ict1531x | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/Documentation/ABI/testing/sysfs-bus-iio-ict1531x b/Documentation/ABI/testing/sysfs-bus-iio-ict1531x
new file mode 100644
index 000000000000..d70d15d5e365
--- /dev/null
+++ b/Documentation/ABI/testing/sysfs-bus-iio-ict1531x
@@ -0,0 +1,11 @@
+What:		/sys/bus/iio/devices/iio:deviceX/magnetic_reset
+KernelVersion:	6.18
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Magnetometer power mode. Setting this attribute will set the
+		requested power mode to trigger a magnetic reset of the TMR
+		sensor with a pulsed current.
+		This mode should be used to get the output data which is
+		within the datasheet's characteristics at power on and
+		if FSR is exceeded. This mode should not be set over
+		+/-1.2 mT in-situ environmental magnetic field.
\ No newline at end of file

-- 
2.34.1


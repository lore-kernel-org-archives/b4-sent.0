From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Tue, 01 Dec 2026 22:12:23 +0300
Subject: [PATCH v6 3/3] MAINTAINERS: Add Cortina Systems CS7542 RTC support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-b4-cs7542-rtc-v6-3-6ada0a6f6e1b@gmail.com>
References: <20261201-b4-cs7542-rtc-v6-0-6ada0a6f6e1b@gmail.com>
In-Reply-To: <20261201-b4-cs7542-rtc-v6-0-6ada0a6f6e1b@gmail.com>
To: Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-rtc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152341; l=866;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=I7qIYAh4s+zkg3kLOSP9Nag13EmnEMz0ZLmVGnNes8s=;
 b=puO8qfzZDAezuOFQRrAw8SukgizaS4Tu3q8puutdQsGrINPIflYrtHW45S9Xfiv7MTEqxKX/K
 lcQWEA7T6x6BZ/gf7IpmHj9u7/9xMF4l9C4LQGzRunLaVMFMnpp+MYE
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Route changes to the CS7542 calendar clock driver and binding
to their subsystem mailing list and the platform maintainer.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 MAINTAINERS | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 44540a1eb2..e7f97fb962 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -2949,6 +2949,13 @@ F:	tools/perf/tests/shell/coresight/*
 F:	tools/perf/util/cs-etm-decoder/*
 F:	tools/perf/util/cs-etm.*
 
+ARM/CORTINA SYSTEMS CS7542 RTC
+M:	Fil Dunsky <filipp.dunsky@gmail.com>
+L:	linux-rtc@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/rtc/cortina,cs7542-rtc.yaml
+F:	drivers/rtc/rtc-cs75xx.c
+
 ARM/CORTINA SYSTEMS GEMINI ARM ARCHITECTURE
 M:	Hans Ulli Kroll <ulli.kroll@googlemail.com>
 M:	Linus Walleij <linusw@kernel.org>

-- 
2.53.0


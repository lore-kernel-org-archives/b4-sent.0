From: Petr Hodina <petr.hodina@protonmail.com>
Date: Sat, 19 Dec 2026 10:59:37 +0100
Subject: [PATCH v3 19/19] maintainers: Add EXPO entry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-expo-colours-v3-19-c48543035f45@protonmail.com>
References: <20261219-b4-expo-colours-v3-0-c48543035f45@protonmail.com>
In-Reply-To: <20261219-b4-expo-colours-v3-0-c48543035f45@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Alexander Martinz <amartinz@shiftphones.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797674365; l=794;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=iOjDkyQD39s5iBX/qG2z8CLUzm6USMcU/8C4gj9qdbA=;
 b=AQSkXw4M1dRHrtx+sSW1eVhNsZdZaFzk0NIuID9TZC2e30TO7bxrbYWiF1XHe3jo3ynpM3501
 nxb2kxnwXLRAsSYDDdxnHsTdTOiT+qCa3VCPbjz/6re8EFnLDhSFkFN
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a MAINTAINERS entry for the expo library covering the core code,
builder, scenes, tests and documentation.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 MAINTAINERS | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 9fe9534d1f1..13e3e943e70 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -1027,6 +1027,17 @@ F:	scripts/event_dump.py
 F:	test/common/event.c
 F:	test/py/tests/test_event_dump.py
 
+EXPO
+M:	Petr Hodina <petr.hodina@protonmail.com>
+S:	Maintained
+F:	boot/expo.c
+F:	boot/expo_build*.c
+F:	boot/scene*.c
+F:	boot/scene_internal.h
+F:	doc/develop/expo.rst
+F:	include/expo.h
+F:	test/boot/expo.c
+
 EXTENSION
 M:	Kory Maincent <kory.maincent@bootlin.com>
 S:	Maintained

-- 
2.56.1


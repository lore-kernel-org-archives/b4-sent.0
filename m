From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Subject: [PATCH 0/2] Input: mt - fix slot assignment when a position
 matches two slots
Date: Mon, 07 Dec 2026 00:19:41 +0100
Message-Id: <20261207-upstream-input-mt-assign-slots-v1-0-00bda65d2e0b@tsv-stahl-riesa.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNwQrCMAyA4VcZORtoF6ngq4iHWuOMuK40qQhj7
 27V43f5/xWUq7DCcVih8ktUltzhdwOke8wTo1y7YXRj8J4ctqJWOc4ouTTD2TCqypRRn4spBtr
 HFNKByBH0SKl8k/dvcDr/re3y4GTfKmzbB5oPtj+CAAAA
X-Change-ID: 20261130-upstream-input-mt-assign-slots-634ac6c73303
To: Henrik Rydberg <rydberg@bitmath.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Hans de Goede <hansg@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796599185; l=1435;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=LZCmF0nMfdeZJaq22Sep06sThAtZUtrsvRc+J0JzQ+I=;
 b=igumiNQtglK75hjDVAUp9ohKz80GP++vIXJaypoNN5T9baAG9vsXCYWIf/QO0HYX5JrF/GGNh
 Nwx5FOwmHsgCpSWyl06cNl4M2QGbzKaSZUAnWwmKbXDePWKg9Vlw2tG
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

input_mt_assign_slots() can give one position to two active slots when
both lie within dmax of it, and the last slot in the array wins instead
of the nearest one. Patch 1 keeps the nearer slot, patch 2 adds KUnit
tests for the case.

Found with a touchscreen driver in development (Maxim MAX11936, RFC on
linux-input [1]) whose contacts appeared twice or jumped for a few
frames when a finger moved near another contact. Tested with the KUnit
suite on UML and on a Nexus 7 2012 (Tegra30, ARM32, on top of v7.4-rc5):
the new case fails without patch 1 and passes with it. On UML the
existing input_core and touchscreen suites still pass. Not tested with a
real touchscreen.

[1] https://lore.kernel.org/r/20261129-upstream-touch-max11936-v1-0-6f98b121b56b@tsv-stahl-riesa.de

Tool use: the patches and this letter were drafted with Claude Code
(Anthropic) and reviewed by me.

---
Patrick Fischer (2):
      Input: mt - give a position to the nearest of several matching slots
      Input: tests - add input_mt_assign_slots() tests

 drivers/input/input-mt.c         |  31 +++++++++---
 drivers/input/tests/input_test.c | 102 ++++++++++++++++++++++++++++++++++++++-
 2 files changed, 126 insertions(+), 7 deletions(-)
---
base-commit: 0d4a5266e498ac7c25511cb1fa40d5f3c0a600bc
change-id: 20261130-upstream-input-mt-assign-slots-634ac6c73303

Best regards,
--  
Patrick Fischer <admin@tsv-stahl-riesa.de>


From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Date: Mon, 07 Dec 2026 00:19:42 +0100
Subject: [PATCH 1/2] Input: mt - give a position to the nearest of several
 matching slots
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-upstream-input-mt-assign-slots-v1-1-00bda65d2e0b@tsv-stahl-riesa.de>
References: <20261207-upstream-input-mt-assign-slots-v1-0-00bda65d2e0b@tsv-stahl-riesa.de>
In-Reply-To: <20261207-upstream-input-mt-assign-slots-v1-0-00bda65d2e0b@tsv-stahl-riesa.de>
To: Henrik Rydberg <rydberg@bitmath.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Hans de Goede <hansg@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796599185; l=3358;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=RDDuQFDfc1v8T414XDbp/vB3HF/ur2PP4mcvsjpRjnQ=;
 b=rPaizlQgqQ5X6bd/QPC6orRsorf3E5fLp6ked23MtfpOXqJsVMleSSlO3ugtNz53g8iKMjYFl
 JL2WWFV+1tEAaP0wAlZ/9DJVjAyUIQDHQJ3zSXOXJf3BzkKzVnSxDC6
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

input_mt_assign_slots() reduces the distance matrix and then lets
input_mt_set_slots() hand each position to the active slots whose
reduced entry is negative. Since commit 73e8a8e777d8 ("Input: MT - make
slot assignment work for overcovered solutions") a slot takes at most
one position, but nothing stops several slots from taking the same
position: each of them overwrites slots[j], so the position ends up in
the last matching slot, not in the nearest one.

This happens with a finite dmax as soon as one position lies within
dmax of two active slots. With a single position the second pass of
find_reduced_matrix() works on one-element columns and pulls every
entry below mu to -1, so both slots match. Example with dmax = 160: a
position 2 px from slot 0 and 111 px from slot 1 is assigned to slot 1,
the contact in slot 0 is released and the finger appears to jump.

When a position already has a slot, keep the nearer of the two. If the
slot being checked loses, it goes on to its next matching position; a
slot that is displaced by a nearer one gets no other position and is
released.

The wrong assignment was found by Claude Code while comparing the
contacts of a touchscreen driver in development against its raw frames.

Fixes: 73e8a8e777d8 ("Input: MT - make slot assignment work for overcovered solutions")
Signed-off-by: Patrick Fischer <admin@tsv-stahl-riesa.de>
---
Tool use: the change and this message were drafted with Claude Code
(Anthropic) and reviewed by me.
---
 drivers/input/input-mt.c | 31 +++++++++++++++++++++++++------
 1 file changed, 25 insertions(+), 6 deletions(-)

diff --git a/drivers/input/input-mt.c b/drivers/input/input-mt.c
index 4fe386fa86af..0a42ba921dd5 100644
--- a/drivers/input/input-mt.c
+++ b/drivers/input/input-mt.c
@@ -421,8 +421,18 @@ static int input_mt_set_matrix(struct input_mt *mt,
 	return w - mt->red;
 }
 
+static int input_mt_dist2(const struct input_mt_slot *s,
+			  const struct input_mt_pos *p)
+{
+	int dx = input_mt_get_value(s, ABS_MT_POSITION_X) - p->x;
+	int dy = input_mt_get_value(s, ABS_MT_POSITION_Y) - p->y;
+
+	return dx * dx + dy * dy;
+}
+
 static void input_mt_set_slots(struct input_mt *mt,
-			       int *slots, int num_pos)
+			       int *slots, const struct input_mt_pos *pos,
+			       int num_pos)
 {
 	struct input_mt_slot *s;
 	int *w = mt->red, j;
@@ -435,10 +445,19 @@ static void input_mt_set_slots(struct input_mt *mt,
 			continue;
 
 		for (j = 0; j != num_pos; j++) {
-			if (w[j] < 0) {
-				slots[j] = s - mt->slots;
-				break;
-			}
+			if (w[j] >= 0)
+				continue;
+			/*
+			 * The reduction can leave more than one active slot
+			 * matching the same position. Give the position to the
+			 * nearest of them; the others are released.
+			 */
+			if (slots[j] >= 0 &&
+			    input_mt_dist2(&mt->slots[slots[j]], &pos[j]) <=
+			    input_mt_dist2(s, &pos[j]))
+				continue;
+			slots[j] = s - mt->slots;
+			break;
 		}
 
 		w += num_pos;
@@ -492,7 +511,7 @@ int input_mt_assign_slots(struct input_dev *dev, int *slots,
 
 	nrc = input_mt_set_matrix(mt, pos, num_pos, mu);
 	find_reduced_matrix(mt->red, num_pos, nrc / num_pos, nrc, mu);
-	input_mt_set_slots(mt, slots, num_pos);
+	input_mt_set_slots(mt, slots, pos, num_pos);
 
 	return 0;
 }

-- 
2.56.1


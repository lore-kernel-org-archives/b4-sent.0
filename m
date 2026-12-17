From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Fri, 18 Dec 2026 03:14:49 +0900
Subject: [PATCH] ASoC: simple-card: Remove additional devices on driver
 unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-simple-card-aux-remove-v1-1-64bcbe7e0e66@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDQAxA4atI1g04I0ylVyldTDOxRvwjqSKId
 3dql9/ivR2MVdjgUeygvIrJNGa4WwHUxvHDKCkbfOmD865Gk2HuGSlqwrhsqDxMK2MTqhAS1dX
 dEeR4Vm5ku8bP19+2vDum7+8Gx3ECeflqfnoAAAA=
X-Change-ID: 20261218-simple-card-aux-remove-f6366dc8371c
To: Mark Brown <broonie@kernel.org>, 
 Kuninori Morimoto <kuninori.morimoto.gx@renesas.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable+noautosel@kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797531288; l=2050;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=Eb7WJP/kmEzpn3+0tAeGEhKgCO66ayLUzrx5megj4Ko=;
 b=yyGn94wBeKtNR46CMg4hQXcgRE6aasN6LG8RpePGkijYr0ab45MuJb9Jli61UT+rTpFSuOnTK
 jIhwGTOb/NNCYVGv5ykTToQAZnQZ9gogUftOuZvyjhTyXnZrrbdWRcB
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The additional devices are created from the additional-devs subnode,
with the card as their parent. of_platform_depopulate() only removes the
children if the parent's own node is marked as a populated bus. Here the
subnode is marked instead, so the call does nothing and the devices stay
registered after the card driver is unbound.

Remove the children directly.

Do not backport this without commit 42d99857d6f0 ("ASoC: core: Move all
users to deferrable card binding"). Before it, the card probe can return
-EPROBE_DEFER after it has created the devices, and would then remove
and create them again on every retry.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message. Tested in User Mode Linux with the
audio-iio-aux driver and an emulated I/O channel: its device is now
removed on unbind and created again on bind. Not tested on hardware.

Fixes: 6d8ad35d119c ("ASoC: simple-card: Handle additional devices")
Cc: stable+noautosel@kernel.org # needs commit 42d99857d6f0
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 sound/soc/generic/simple-card.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/sound/soc/generic/simple-card.c b/sound/soc/generic/simple-card.c
index a033ab6e2..abfe24667 100644
--- a/sound/soc/generic/simple-card.c
+++ b/sound/soc/generic/simple-card.c
@@ -496,7 +496,12 @@ static void simple_depopulate_aux(void *data)
 {
 	struct simple_util_priv *priv = data;
 
-	of_platform_depopulate(simple_priv_to_dev(priv));
+	/*
+	 * The devices were created from the additional-devs subnode, so
+	 * of_platform_depopulate() would not find them.
+	 */
+	device_for_each_child_reverse(simple_priv_to_dev(priv), NULL,
+				      of_platform_device_destroy);
 }
 
 static int simple_populate_aux(struct simple_util_priv *priv)

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261218-simple-card-aux-remove-f6366dc8371c

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>


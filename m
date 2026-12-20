From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Sun, 20 Dec 2026 19:01:45 +0900
Subject: [PATCH v2] ASoC: simple-card: Remove additional devices on driver
 unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-simple-card-aux-remove-v2-1-ab937099b31a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQqDMBBFryJZd4qJJUpXvYe4iOOoU4yRRINFv
 HvVHqDLB++/v4lAnimIZ7IJT5EDu/EAdUsE9mbsCLg5WKhUaalkAYHtNBCg8Q2YZQVP1kWCVmd
 aN1hkuURxjCdPLa9XuKx+HJb6TTiftdPoOczOf67nKE/v70mUIEE/aqwpp5S0fnXW8HBHZ0W17
 /sXsldqaM4AAAA=
X-Change-ID: 20261218-simple-card-aux-remove-f6366dc8371c
To: Mark Brown <broonie@kernel.org>, 
 Kuninori Morimoto <kuninori.morimoto.gx@renesas.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797760904; l=2944;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=a39MGP3XXXB/NqhGXsB+J+QlCs2FQ+p7J6BCsyEMai8=;
 b=pvwQ3+I4VKWtBX6ka2KwsDjgmNLeynog437GruVW0mmVVVteVmI8gFyTdnkqSmOuuqK/gM8un
 eLdjp2tM/UiAll8MLPZ0OzcfIXsKnxpkdgJ9aQpqhgQjdQ24GnNeL7+
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The additional devices are created from the additional-devs subnode,
with the card as their parent. of_platform_depopulate() only removes the
children if the parent's own node is marked as a populated bus. Here the
subnode is marked instead, so the call does nothing and the devices stay
registered after the card driver is unbound.

Remove the children directly, and then clear the mark of the subnode as
of_platform_depopulate() would. Otherwise a node that an overlay adds
under the subnode while the card is unbound still gets a device, which
has no parent and is not removed by a later unbind.

Do not backport this without commit 42d99857d6f0 ("ASoC: core: Move all
users to deferrable card binding"). Before it, the card probe can return
-EPROBE_DEFER after it has created the devices, and would then remove
and create them again on every retry.

Found by code inspection.

Tested in User Mode Linux with the audio-iio-aux driver and an emulated
I/O channel: its device is now removed on unbind and created again on
bind, and a node added under the subnode while the card is unbound no
longer gets a device. Not tested on hardware.

Fixes: 6d8ad35d119c ("ASoC: simple-card: Handle additional devices")
Cc: stable@vger.kernel.org # 7.2.x
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
Changes in v2:
- Also clear OF_POPULATED_BUS of the additional-devs subnode after
  removing the devices, as of_platform_depopulate() does for its own
  node. Otherwise a node that an overlay adds under the subnode while the
  card is unbound still gets a device without a parent (Sashiko).
- Link to v1: https://patch.msgid.link/20261218-simple-card-aux-remove-v1-1-64bcbe7e0e66@gmail.com
---
 sound/soc/generic/simple-card.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/sound/soc/generic/simple-card.c b/sound/soc/generic/simple-card.c
index a033ab6e2..555d66203 100644
--- a/sound/soc/generic/simple-card.c
+++ b/sound/soc/generic/simple-card.c
@@ -495,8 +495,17 @@ static int simple_for_each_link(struct simple_util_priv *priv,
 static void simple_depopulate_aux(void *data)
 {
 	struct simple_util_priv *priv = data;
+	struct device *dev = simple_priv_to_dev(priv);
+	struct device_node *node __free(device_node) =
+		of_get_child_by_name(dev->of_node, PREFIX "additional-devs");
 
-	of_platform_depopulate(simple_priv_to_dev(priv));
+	/*
+	 * The devices were created from the additional-devs subnode, so
+	 * of_platform_depopulate() would not find them.
+	 */
+	device_for_each_child_reverse(dev, NULL, of_platform_device_destroy);
+	if (node)
+		of_node_clear_flag(node, OF_POPULATED_BUS);
 }
 
 static int simple_populate_aux(struct simple_util_priv *priv)

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261218-simple-card-aux-remove-f6366dc8371c

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>


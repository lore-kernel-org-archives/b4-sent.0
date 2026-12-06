From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Date: Mon, 07 Dec 2026 00:17:18 +0100
Subject: [PATCH] ASoC: tegra: Don't report jack events to a freed jack
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-upstream-tegra-asoc-jack-v1-1-462865a0d2cb@tsv-stahl-riesa.de>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm3CjGZAr2Jc1KFAMQJpB0JCu
 LujLt/i/x2MVdjgVuygvIrJNGa4UwGxp7FjlCYbfOmDc97jMltSpjcm7pSQbIo4UHxhc3aXOpR
 VaKsr5HxWbmX7re+Pv215DhzT9wfH8QGmd2oPfAAAAA==
X-Change-ID: 20261122-upstream-tegra-asoc-jack-d31486076f79
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Ion Agorria <ion@agorria.com>
Cc: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, Dmitry Osipenko <digetx@gmail.com>, 
 Svyatoslav Ryhel <clamor95@gmail.com>, Sheetal <sheetal@nvidia.com>, 
 linux-sound@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796599041; l=8111;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=RwEzDUwvWb8DMC5xeGkmHTMvfMbSZnX1RZB38RMT9k4=;
 b=wZXLXUyOCjobFnIHStELSQQLrS+f7Omisg7YxUFLOLx5rb5TTtyANFyIwZ8NCvw+Go/npT6r7
 zsThygZRcQPAdNGL24/WG8UbbKNRUOsaPE+1DlA2Na0ifvCE701ISih
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unbinding the codec driver while the Tegra sound card is registered
frees the card and its struct snd_jack, but the jack detection GPIOs
keep reporting to it: snd_soc_jack_add_gpios() ties the GPIO, its IRQ
and its delayed work to the platform device of the machine driver,
which stays bound. On a Tegra Note 7 (Tegra114, RT5639) with a v7.3
based kernel and slub_debug=FZP, unbinding the codec and then toggling
the detection GPIO gives

  Unable to handle kernel paging request at virtual address 6b6b6b7b
  Workqueue: events_power_efficient gpio_work
  PC is at snd_jack_report+0x3c/0x174
  LR is at snd_soc_jack_report+0xfc/0x23c

The driver also adds the GPIOs from the DAI link init callback, i.e. on
every bind of the card. A later bind adds the same GPIO a second time,
which requests the shared IRQ again and reinitialises a work item that
may still be pending.

Request the detection GPIOs only on the first bind, point them at the
new jack on later binds, and stop reporting to the jack from the DAI
link exit callback, which runs before the card is freed. The core runs
the exit callback only for a link whose init callback succeeded, so
call it from the error path of the init callback as well: a GPIO may
already point at a jack that is freed when the bind fails.

The use-after-free was found with the help of an LLM coding assistant
(Claude Code), which traced the oops to the freed jack.

Fixes: cc8f70f56039 ("ASoC: tegra: Unify ASoC machine drivers")
Signed-off-by: Patrick Fischer <admin@tsv-stahl-riesa.de>
---
Tested with slub_debug=FZP on two boards; the patched kernels had the
same code as this patch.

Tegra Note 7 (Tegra114, RT5639): unbind the codec, then toggle the
detection GPIO. A v7.3 based kernel without the patch gives the oops
above. A v7.4-rc3 based kernel with it gives no oops and no SLUB
report, and the jack reports again after the codec is bound again. The
detection GPIO of this board revision does not toggle, so
nvidia,hp-det-gpios pointed at the volume-down key for the test.

Nexus 7 2012 (Tegra30, RT5640), v7.4-rc5: unbind the codec, then suspend
and resume. The PM notifier of snd_soc_jack_add_gpios() queues the
detection work after resume. Without the patch that gives the same oops
in snd_jack_report(), with it there is none, and the card comes back
after the codec is bound again.

The headset and microphone jacks were not tested.

simple-card and audio-graph-card now free the jack GPIOs when the card
is removed (b59a20808727, 698fdd31522c). That does not work here: the
driver gets the descriptors with devm_gpiod_get_optional() in probe, and
with "nvidia,coupled-mic-hp-det" two jacks share one descriptor, so it
would put descriptors that the driver still holds. Getting them on every
card bind would be the cleaner rework; I can do that if you prefer it.

Svyatoslav's "ASoC: tegra: Consolidate and update tegra_asoc_machine"
series changes the same function and would have to be rebased on top of
this fix.

Tool use: Claude Code also wrote the fix, the test scripts and the
texts. I reviewed the change; the tests ran on my devices.
---
 sound/soc/tegra/tegra_asoc_machine.c | 75 +++++++++++++++++++++++++++++++-----
 1 file changed, 66 insertions(+), 9 deletions(-)

diff --git a/sound/soc/tegra/tegra_asoc_machine.c b/sound/soc/tegra/tegra_asoc_machine.c
index c4e62e2b7fd0..f72ed1321c74 100644
--- a/sound/soc/tegra/tegra_asoc_machine.c
+++ b/sound/soc/tegra/tegra_asoc_machine.c
@@ -10,6 +10,7 @@
 #include <linux/of.h>
 #include <linux/platform_device.h>
 #include <linux/slab.h>
+#include <linux/workqueue.h>
 
 #include <sound/core.h>
 #include <sound/jack.h>
@@ -138,6 +139,54 @@ static const struct snd_kcontrol_new tegra_machine_controls[] = {
 	SOC_DAPM_PIN_SWITCH("Mic Jack"),
 };
 
+/*
+ * snd_soc_jack_add_gpios() ties the detection GPIO, its IRQ and its work to
+ * the platform device, while the jack it reports to is freed together with
+ * the sound card. The card can be unbound and bound again while the platform
+ * device stays bound, for example when the codec driver is unbound. Request
+ * the GPIOs only on the first bind and point them at the new jack on later
+ * binds.
+ */
+static int tegra_machine_jack_add_gpio(struct snd_soc_jack *jack,
+				       struct snd_soc_jack_gpio *gpio)
+{
+	int err;
+
+	if (gpio->jack) {
+		/* Report the current state to the new jack */
+		schedule_delayed_work(&gpio->work,
+				      msecs_to_jiffies(gpio->debounce_time));
+		return 0;
+	}
+
+	err = snd_soc_jack_add_gpios(jack, 1, gpio);
+	if (err)
+		gpio->jack = NULL;
+
+	return err;
+}
+
+/* Stop reporting to a jack that is going to be freed with the card */
+static void tegra_machine_jack_detach_gpio(struct snd_soc_jack *jack,
+					   struct snd_soc_jack_gpio *gpio)
+{
+	if (!gpio->jack)
+		return;
+
+	WRITE_ONCE(jack->jack, NULL);
+	cancel_delayed_work_sync(&gpio->work);
+}
+
+static void tegra_asoc_machine_exit(struct snd_soc_pcm_runtime *rtd)
+{
+	tegra_machine_jack_detach_gpio(&tegra_machine_hp_jack,
+				       &tegra_machine_hp_jack_gpio);
+	tegra_machine_jack_detach_gpio(&tegra_machine_headset_jack,
+				       &tegra_machine_headset_jack_gpio);
+	tegra_machine_jack_detach_gpio(&tegra_machine_mic_jack,
+				       &tegra_machine_mic_jack_gpio);
+}
+
 int tegra_asoc_machine_init(struct snd_soc_pcm_runtime *rtd)
 {
 	struct snd_soc_card *card = rtd->card;
@@ -159,13 +208,13 @@ int tegra_asoc_machine_init(struct snd_soc_pcm_runtime *rtd)
 		if (err) {
 			dev_err(rtd->dev,
 				"Headphones Jack creation failed: %d\n", err);
-			return err;
+			goto err_exit;
 		}
 
 		tegra_machine_hp_jack_gpio.desc = machine->gpiod_hp_det;
 
-		err = snd_soc_jack_add_gpios(&tegra_machine_hp_jack, 1,
-					     &tegra_machine_hp_jack_gpio);
+		err = tegra_machine_jack_add_gpio(&tegra_machine_hp_jack,
+						  &tegra_machine_hp_jack_gpio);
 		if (err)
 			dev_err(rtd->dev, "HP GPIOs not added: %d\n", err);
 	}
@@ -179,13 +228,13 @@ int tegra_asoc_machine_init(struct snd_soc_pcm_runtime *rtd)
 		if (err) {
 			dev_err(rtd->dev,
 				"Headset Jack creation failed: %d\n", err);
-			return err;
+			goto err_exit;
 		}
 
 		tegra_machine_headset_jack_gpio.desc = machine->gpiod_hp_det;
 
-		err = snd_soc_jack_add_gpios(&tegra_machine_headset_jack, 1,
-					     &tegra_machine_headset_jack_gpio);
+		err = tegra_machine_jack_add_gpio(&tegra_machine_headset_jack,
+						  &tegra_machine_headset_jack_gpio);
 		if (err)
 			dev_err(rtd->dev, "Headset GPIOs not added: %d\n", err);
 	}
@@ -198,7 +247,7 @@ int tegra_asoc_machine_init(struct snd_soc_pcm_runtime *rtd)
 						 ARRAY_SIZE(tegra_machine_mic_jack_pins));
 		if (err) {
 			dev_err(rtd->dev, "Mic Jack creation failed: %d\n", err);
-			return err;
+			goto err_exit;
 		}
 
 		tegra_machine_mic_jack_gpio.data = machine;
@@ -210,13 +259,19 @@ int tegra_asoc_machine_init(struct snd_soc_pcm_runtime *rtd)
 			tegra_machine_mic_jack_gpio.jack_status_check = coupled_mic_hp_check;
 		}
 
-		err = snd_soc_jack_add_gpios(&tegra_machine_mic_jack, 1,
-					     &tegra_machine_mic_jack_gpio);
+		err = tegra_machine_jack_add_gpio(&tegra_machine_mic_jack,
+						  &tegra_machine_mic_jack_gpio);
 		if (err)
 			dev_err(rtd->dev, "Mic GPIOs not added: %d\n", err);
 	}
 
 	return 0;
+
+err_exit:
+	/* The exit callback only runs for a link that was initialised */
+	tegra_asoc_machine_exit(rtd);
+
+	return err;
 }
 EXPORT_SYMBOL_GPL(tegra_asoc_machine_init);
 
@@ -552,6 +607,8 @@ int tegra_asoc_machine_probe(struct platform_device *pdev)
 	if (asoc->add_common_snd_ops)
 		card->dai_link->ops = &tegra_machine_snd_ops;
 
+	card->dai_link->exit = tegra_asoc_machine_exit;
+
 	err = snd_soc_of_parse_aux_devs(card, "nvidia,aux-devs");
 	if (err)
 		return err;

---
base-commit: f8c9e089ed5c8daf78ca92ff0229ea696a29bcbd
change-id: 20261122-upstream-tegra-asoc-jack-d31486076f79

Best regards,
--  
Patrick Fischer <admin@tsv-stahl-riesa.de>


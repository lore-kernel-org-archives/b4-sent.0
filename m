From: Hugo Sales <hugo@hsal.es>
Date: Sun, 27 Dec 2026 22:04:03 +0000
Subject: [PATCH 1/4] platform/asus: asus-nb-wmi: Ignore XG Mobile events
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-asus-wmi-egpu-notify-v1-1-9ff6ad3a6f91@hsal.es>
References: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
In-Reply-To: <20261227-asus-wmi-egpu-notify-v1-0-9ff6ad3a6f91@hsal.es>
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>, 
 Ahmed Yaseen <yaseen@ghoul.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1744; i=hugo@hsal.es;
 h=from:subject:message-id; bh=wdlHL1Dh77dSjh6IyOIS1gCz8z4JlX6nTiQo5Xqu2OM=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsg27g703KAt+vfjns5+hsW6frMixgwzrPVpPGtvtf
 V+4cUpHomJHKQuDGBeDrJgii+4NTwaWiZNn5hQ9XwIzh5UJZAgDF6cATOSUDCPDh/O6CY1fJuvK
 N9jFB55v2Xv1xpVNqU84N8bNYRb7+/W7F8M/S4HnlV/3WF+a9IDD7PG/Mq2gjkyrCs5uqdT1Zaf
 lDyzlBwDdxUp1
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ASUS ROG Flow X13 GV301QH sends WMI events when the state of its XG
Mobile connector changes, and when the GPU behind it is ejected. The keymap
has no entries for them, so asus-wmi logs lines like

  asus_wmi: Unknown key code 0xba

and reports KEY_UNKNOWN, though nobody pressed a key

In that laptop's DSDT, 0xB9, 0xBA and 0xBB are about the connector. 0xBE
asks the OS to eject the GPU, 0xC2 says it is ejected and 0xBC that the
eject took more than 20 seconds

Ignore them, like the external display notification 0xC0

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/platform/asus/asus-nb-wmi.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/platform/asus/asus-nb-wmi.c b/drivers/platform/asus/asus-nb-wmi.c
index 756e3ab23d3a5..3901bcbaa094d 100644
--- a/drivers/platform/asus/asus-nb-wmi.c
+++ b/drivers/platform/asus/asus-nb-wmi.c
@@ -721,7 +721,13 @@ static const struct key_entry asus_nb_wmi_keymap[] = {
 	{ KE_KEY, 0xAE, { KEY_FN_F5 } }, /* Fn+F5 fan mode on 2020+ */
 	{ KE_KEY, 0xB3, { KEY_PROG4 } }, /* AURA */
 	{ KE_KEY, 0xB5, { KEY_CALC } },
+	{ KE_IGNORE, 0xB9, }, /* XG Mobile plug/unplug notification */
+	{ KE_IGNORE, 0xBA, }, /* XG Mobile connect/disconnect notification */
+	{ KE_IGNORE, 0xBB, }, /* XG Mobile notification */
+	{ KE_IGNORE, 0xBC, }, /* GPU eject timeout notification */
+	{ KE_IGNORE, 0xBE, }, /* GPU eject request notification */
 	{ KE_IGNORE, 0xC0, }, /* External display connect/disconnect notification */
+	{ KE_IGNORE, 0xC2, }, /* GPU eject done notification */
 	{ KE_KEY, 0xC4, { KEY_KBDILLUMUP } },
 	{ KE_KEY, 0xC5, { KEY_KBDILLUMDOWN } },
 	{ KE_KEY, 0xCA, { KEY_F13 } }, /* Noise cancelling on Expertbook B9 */

-- 
2.56.1


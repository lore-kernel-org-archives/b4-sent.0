From: Igor Velkov <iav@iav.lv>
Date: Mon, 30 Nov 2026 07:04:38 +0000
Subject: [PATCH net v9 4/5] net: phy: run a postponed PHY interrupt handler
 directly on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-b4-phylib-mac-pm-irq-v3-v9-4-7b9c3c9ac9f7@iav.lv>
References: <20261130-b4-phylib-mac-pm-irq-v3-v9-0-7b9c3c9ac9f7@iav.lv>
In-Reply-To: <20261130-b4-phylib-mac-pm-irq-v3-v9-0-7b9c3c9ac9f7@iav.lv>
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Thomas Gleixner <tglx@kernel.org>, linux-pm@vger.kernel.org, 
 Maxime Chevallier <maxime.chevallier@bootlin.com>, 
 Lukas Wunner <lukas@wunner.de>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>, 
 Wei Fang <wei.fang@nxp.com>, 
 =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund@ragnatech.se>, 
 Paul Barker <paul@pbarker.dev>, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Doug Berger <opendmb@gmail.com>, 
 Thangaraj Samynathan <Thangaraj.S@microchip.com>, 
 Shenwei Wang <shenwei.wang@nxp.com>, 
 Haoning Cheng <Haoning.CHENG@cn.bosch.com>, 
 Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5865; i=iav@iav.lv;
 h=from:subject:message-id; bh=MvhLGwGvovpP43emQOP3KZ/BIaSG3tp9dOOwD/EbBj4=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNm8ClztruJX5gkuZPlYysO97sw9l5438+UvrF/Vbn35R
 ufmP5vMOkpZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEnpUzMpxj8rY023Hi1LTq
 Au19s+cc0jRkkuQ7b3Rk75Ft4k02We8Y/me8eaO5zN/64XT3N2G3d78/svW+6PHOSxN6nb49UlO
 v/coFAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mdio_bus_phy_resume_irq() reruns a postponed interrupt with
irq_wake_thread(). A PHY interrupt behind a nested threaded interrupt
controller, such as an I2C or SPI GPIO expander, has no interrupt
thread, so irq_wake_thread() does nothing and the postponed interrupt
is lost: the PHY keeps its status latched and its INT line asserted.

For a PHY that the MDIO bus suspended, mdio_bus_phy_resume() calls
phy_init_hw() before the rerun, and config_intr() there acknowledges
the latched status in drivers such as realtek. A PHY that the bus did
not suspend, as with Wake-on-LAN enabled, gets no phy_init_hw() and
loses the interrupt today. A later patch brings PHYs with MAC-managed
PM under postponing, and stmmac, for one, does not call phy_init_hw()
on resume.

Call the PHY driver's handler from mdio_bus_phy_resume_irq(), as
phy_interrupt() does, but only for a PHY that has its interrupt
requested: on a shared line irq_rerun outlives phy_free_interrupt(),
and the handler would run on a PHY that no longer uses the line.
Hold irq_pm_lock across the call and around phy_disable_interrupts()
in phy_free_interrupt(), so that the free waits for the handler, as
free_irq() waits for the thread.

The interrupts flag does not tell whether the interrupt is requested:
some drivers, such as dp83867 and micrel, set it in their resume
callbacks. Add irq_requested for that; only phy_request_interrupt() and
phy_free_interrupt() write it, under irq_pm_lock held across
request_threaded_irq() and free_irq().

Fixes: 1758bde2e4aa ("net: phy: Don't trigger state machine while in suspend")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/net/phy/phy.c        |  8 +++++---
 drivers/net/phy/phy_device.c | 13 ++++++++++---
 include/linux/phy.h          |  7 +++++--
 3 files changed, 20 insertions(+), 8 deletions(-)

diff --git a/drivers/net/phy/phy.c b/drivers/net/phy/phy.c
index b91723867892..6dce49f01d2b 100644
--- a/drivers/net/phy/phy.c
+++ b/drivers/net/phy/phy.c
@@ -1488,11 +1488,13 @@ void phy_request_interrupt(struct phy_device *phydev)
 	mutex_lock(&phydev->irq_pm_lock);
 	if (phydev->irq_rerun && !irq_has_action(phydev->irq_rerun_line))
 		phydev->irq_rerun = false;
-	mutex_unlock(&phydev->irq_pm_lock);
 
 	err = request_threaded_irq(phydev->irq, NULL, phy_interrupt,
 				   IRQF_ONESHOT | IRQF_SHARED,
 				   phydev_name(phydev), phydev);
+	phydev->irq_requested = !err;
+	mutex_unlock(&phydev->irq_pm_lock);
+
 	if (err) {
 		phydev_warn(phydev, "Error %d requesting IRQ %d, falling back to polling\n",
 			    err, phydev->irq);
@@ -1516,10 +1518,10 @@ EXPORT_SYMBOL(phy_request_interrupt);
  */
 void phy_free_interrupt(struct phy_device *phydev)
 {
-	phy_disable_interrupts(phydev);
-
 	mutex_lock(&phydev->irq_pm_lock);
+	phy_disable_interrupts(phydev);
 	free_irq(phydev->irq, phydev);
+	phydev->irq_requested = false;
 	/* free_irq() shuts down a line left without users and the next request
 	 * resets its depth; mdio_bus_phy_resume_irq() enables a shared line.
 	 */
diff --git a/drivers/net/phy/phy_device.c b/drivers/net/phy/phy_device.c
index 2d2058c29f30..16b398794486 100644
--- a/drivers/net/phy/phy_device.c
+++ b/drivers/net/phy/phy_device.c
@@ -355,12 +355,19 @@ static __maybe_unused void mdio_bus_phy_resume_irq(struct phy_device *phydev)
 	mutex_lock(&phydev->irq_pm_lock);
 	if (phy_interrupt_is_valid(phydev))
 		synchronize_irq(phydev->irq);
-	/* The PHY may have fallen back to polling since it disabled the line */
+	/* The PHY may have fallen back to polling since it disabled the line,
+	 * or freed its interrupt while another user keeps the line.
+	 */
 	if (phydev->irq_rerun) {
 		phydev->irq_rerun = false;
 		enable_irq(phydev->irq_rerun_line);
-		if (phydev->irq == phydev->irq_rerun_line)
-			irq_wake_thread(phydev->irq, phydev);
+		/* A nested threaded line has no thread; we run the handler */
+		if (phydev->irq == phydev->irq_rerun_line &&
+		    phydev->irq_requested) {
+			mutex_lock(&phydev->lock);
+			phydev->drv->handle_interrupt(phydev);
+			mutex_unlock(&phydev->lock);
+		}
 	}
 	mutex_unlock(&phydev->irq_pm_lock);
 }
diff --git a/include/linux/phy.h b/include/linux/phy.h
index 42004e45fb3a..23d88cfa858b 100644
--- a/include/linux/phy.h
+++ b/include/linux/phy.h
@@ -653,6 +653,7 @@ struct phy_oatc14_sqi_capability {
  *                 handling shall be postponed until PHY has resumed
  * @irq_rerun: Set by the postponed interrupt that disabled the line
  * @irq_rerun_line: The line the postponed interrupt disabled
+ * @irq_requested: Set while the PHY has its interrupt requested
  * @default_timestamp: Flag indicating whether we are using the phy
  *		       timestamp as the default one
  * @interface: enum phy_interface_t value
@@ -677,6 +678,7 @@ struct phy_oatc14_sqi_capability {
  * @lock:  Mutex for serialization access to PHY
  * @irq_pm_lock: Held by the PM callbacks, and by the requesting and freeing
  *               of the interrupt where they test and clear @irq_rerun;
+ *               protects @irq_requested; taken before @lock;
  *               phy_interrupt() never takes it
  * @state_queue: Work queue for state machine
  * @link_down_events: Number of times link was lost
@@ -735,6 +737,7 @@ struct phy_device {
 	bool irq_suspended;
 	bool irq_rerun;
 	int irq_rerun_line;
+	bool irq_requested;
 
 	unsigned default_timestamp:1;
 
@@ -812,8 +815,8 @@ struct phy_device {
 	struct delayed_work state_queue;
 
 	struct mutex lock;
-	/* Held where the PM callbacks and the requesting and freeing of the
-	 * interrupt test and clear irq_rerun
+	/* Protects irq_requested; held where the PM callbacks and the interrupt
+	 * request and free paths test and clear irq_rerun
 	 */
 	struct mutex irq_pm_lock;
 

-- 
2.43.0


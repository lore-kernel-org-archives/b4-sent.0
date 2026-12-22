From: Bin Luo <luob87709@gmail.com>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Geert Uytterhoeven <geert+renesas@glider.be>
Cc: linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH 0/3] gpio: fix configfs dependency locking races in virtual
 GPIO drivers
Date: Tue, 22 Dec 2026 20:43:03 +0800
Message-ID: <20261222124303.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797943383; l=2070;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=LKcmt9JjwbabZfMQ7lw+DGwvOsPM/6eN2rSpzF7hgG0=;
 b=gMWkuFFrdi1+9st4O+nYs0KumFtGYEkGVgCJnPDn9w/3ihNGbIJ7tInKWlqCXYwGmW140gnUo
 SscrXeZaIxAAn4m4LL/5cXM/It18vr3ly1+Qq3xFQFzbAGZ+py9jt+C
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The three configfs-based virtual GPIO drivers (gpio-sim, gpio-virtuser,
and gpio-aggregator) share the same *_lockup_configfs() pattern in their
live attribute store handlers, calling configfs_depend_item_unlocked()
and configfs_undepend_item_unlocked() outside dev->lock / aggr->lock.

This causes KASAN slab-use-after-free, list-poison GPF, and
BUG_ON(sd->s_dependent_count < 1) crashes in configfs_undepend_item()
under concurrent live_store() vs mkdir/rmdir operations (and in gpio-sim
even single-threaded by creating a hog directory while live=1, because
gpio_sim_line_config_make_hog_item() does not reject live devices).

This series fixes all three drivers consistently by:
- Serializing configfs dependency locking under subsys->su_mutex ->
  dev->lock (aggr->lock), releasing su_mutex before device activation
  while keeping the device mutex held across activation and rollback.
- Checking item->ci_group and configfs_depend_item_unlocked() return
  values and tracking depended items explicitly so partial failures and
  deactivation always undepend the exact set of depended items.
- Locking empty leaf groups (banks in gpio-sim, lookups in
  gpio-virtuser) and rejecting hog creation while live in gpio-sim.

Verified on x86_64 KVM with KASAN and PROVE_LOCKING (lockdep) enabled:
all single-threaded and multi-threaded crash reproducers fail cleanly
with zero KASAN/lockdep/WARN/BUG splats, and full functional + teardown
regression tests pass across all three drivers (including gpio-aggregator
legacy sysfs new_device/delete_device).

Bin Luo (3):
  gpio: sim: serialize configfs dependency locking and reject hog while
    live
  gpio: virtuser: serialize configfs dependency locking
  gpio: aggregator: serialize configfs dependency locking

 drivers/gpio/gpio-aggregator.c |  94 ++++++++++++++++++------
 drivers/gpio/gpio-sim.c        | 126 ++++++++++++++++++++++++++-------
 drivers/gpio/gpio-virtuser.c   | 115 ++++++++++++++++++++++++------
 3 files changed, 264 insertions(+), 71 deletions(-)

-- 
2.43.0



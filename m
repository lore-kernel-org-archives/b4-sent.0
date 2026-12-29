From: Andrew Bradford <andrew.bradford@konsulko.com>
Date: Tue, 29 Dec 2026 12:18:30 -0500
Subject: [PATCH scarthgap] documentation: catch remaining git:// poky refs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-scarthgap-git-https-v1-1-7eb1b74a6c79@konsulko.com>
X-B4-Tracking: v=1; b=H4sIAGXrM2sC/z3MQQqEMAxA0atI1gamcRg6XkVc1BrbbLQ0RQTx7
 hYXLv/i/ROUs7BC35yQeReVba1h2gZ8dGtglLk20Id+huiP0xfVu1xicAmDFIylJEVvFuqsnS1
 RBxWnzIscz3iAF8B4XTdYI/h8cwAAAA==
X-Change-ID: 20261229-b4-scarthgap-git-https-c1f2388d8223
To: docs@lists.yoctoproject.org
Cc: Andrew Bradford <andrew.bradford@konsulko.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4841;
 i=andrew.bradford@konsulko.com; h=from:subject:message-id;
 bh=J2U3ZgRRl03WUNFwoVxd+6fU0+tmNyroG9aAirutZKg=;
 b=owEBbQKS/ZANAwAKAfhPCOXsneukAcsmYgBrM+t4SFU+4RULmUWbMOJYlSdBacXN9/fjYiPSi
 Jv/gGt3EeyJAjMEAAEKAB0WIQTOQR2Ydu9jaP7t+VH4Twjl7J3rpAUCazPreAAKCRD4Twjl7J3r
 pCDlD/9ROedidBx0WQ1fHO2Ao1vVvXiWUEkz1e/4g7wk2gOAgKTQ/Xi8vABwsYJPh7XqlfHNAp/
 IqV8L1BxanxGZaN1Y8xyRxlsDi4nSYMQSSXhZe0a4TZ6KcLmd8k709iIyjAQ/vkKvQMTgyyonZh
 PKdg+S2iJtUMzjSCK9KA7DZ+Ma0cPkwJDFABHEW2hm/2U8Az7g+Gfwf5K3lHecW2436ljgJ9hxv
 CZIxYUjONr1SLHCsJACANX4RvXlX52tO0Z1H9LXF0034+30aosZzmr/d4yeNMpyM/EDhf4ANV2/
 twhK3FAJfcrQcw3bA5vz06zO9Y7Vqeh2fOqet7zLElgvA0RXKghgfV36G2ajokOVaGou9VBvQHo
 n+GRMSrph61g/WJ0wATDkByWNXsibvgsxnYXWxpwc2GfEG3UFPr504PRg2noQerKYcDiFWTLu0K
 WLo2/hng1Ei6kmsLNFy1Gq3aqcCr7X0PiMl+hPhfHi8G2JmcTnBUJPm0sVI/HfwMg6l2M7D9a0o
 CxHOcooSDevoALKpBHkgLrRSaaVByGa1mk754rSQy1CFlk/R83nKPdTeywMzCpEaYk8a3+FM3ge
 SeaZ3A2huv2agXHdNDMrFD8nysR8KdEGUT37nbdQ0mQzz/E+ZcR/5b7Zzrx7gp+0ujzAKdY8Sgp
 pl6b6uUXSZVGo4A==
X-Developer-Key: i=andrew.bradford@konsulko.com; a=openpgp;
 fpr=CE411D9876EF6368FEEDF951F84F08E5EC9DEBA4
X-Endpoint-Received: by B4 Relay for andrew.bradford@konsulko.com/default with auth_id=2045
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

c41b8dae58522bad38a2c65df6cadfbe40a29d4e 'documentation: use "https"
protocol for git.yoctoproject.org' previously changed many of the
references to using git://git.yoctoproject.org but missed a small number
of them.  Fix those remaining instances, which are all regarding poky,
hence may not have been fixed in newer docs branches or backport commits
due to poky deprecation.

Signed-off-by: Andrew Bradford <andrew.bradford@konsulko.com>
---
 documentation/README                         | 2 +-
 documentation/brief-yoctoprojectqs/index.rst | 2 +-
 documentation/dev-manual/licenses.rst        | 2 +-
 documentation/dev-manual/start.rst           | 2 +-
 documentation/ref-manual/terms.rst           | 4 ++--
 5 files changed, 6 insertions(+), 6 deletions(-)

diff --git a/documentation/README b/documentation/README
index 93351151440de417847c39388bbb46e4309c6d85..38aadea753c31ff484343adfbe7fad3cbbd5e90f 100644
--- a/documentation/README
+++ b/documentation/README
@@ -27,7 +27,7 @@ these instances.
                              Changes and patches are first pushed to the
                              yocto-docs Git repository.  Later, they make it
                              into the poky Git repository found at
-                             git://git.yoctoproject.org/poky.
+                             https://git.yoctoproject.org/poky.
 
 Manual Organization
 ===================
diff --git a/documentation/brief-yoctoprojectqs/index.rst b/documentation/brief-yoctoprojectqs/index.rst
index 901bf8bcfd43d7971eb02bd1e5ea86dc2a6f96b2..1a3a8951e20032ddd63f4d1bc1314eeeeff45bb7 100644
--- a/documentation/brief-yoctoprojectqs/index.rst
+++ b/documentation/brief-yoctoprojectqs/index.rst
@@ -92,7 +92,7 @@ commands to clone the Poky repository.
 
 .. code-block:: shell
 
-   $ git clone git://git.yoctoproject.org/poky
+   $ git clone https://git.yoctoproject.org/poky
    Cloning into 'poky'...
    remote: Counting
    objects: 432160, done. remote: Compressing objects: 100%
diff --git a/documentation/dev-manual/licenses.rst b/documentation/dev-manual/licenses.rst
index bffff3675f3217a3f6d369cff6f07a14a678504f..2b36a9a3ddf83d2ca851df421211b454d8e6289a 100644
--- a/documentation/dev-manual/licenses.rst
+++ b/documentation/dev-manual/licenses.rst
@@ -470,7 +470,7 @@ example:
 .. code-block:: shell
 
    # We built using the dunfell branch of the poky repo
-   $ git clone -b dunfell git://git.yoctoproject.org/poky
+   $ git clone -b dunfell https://git.yoctoproject.org/poky
    $ cd poky
    # We built using the release_branch for our layers
    $ git clone -b release_branch git://git.mycompany.com/meta-my-bsp-layer
diff --git a/documentation/dev-manual/start.rst b/documentation/dev-manual/start.rst
index d54f95c10621556aa5f63b09df5407ec29154927..167c2be36d60c5b79fd672077fe45f994dbaf588 100644
--- a/documentation/dev-manual/start.rst
+++ b/documentation/dev-manual/start.rst
@@ -594,7 +594,7 @@ Follow these steps to create a local version of the upstream
    ``poky`` repository and uses the default name "poky" for your local
    repository::
 
-      $ git clone git://git.yoctoproject.org/poky
+      $ git clone https://git.yoctoproject.org/poky
       Cloning into 'poky'...
       remote: Counting objects: 432160, done.
       remote: Compressing objects: 100% (102056/102056), done.
diff --git a/documentation/ref-manual/terms.rst b/documentation/ref-manual/terms.rst
index 9f610614159ade1333cb3c6b51d7d4e49e4c7eb8..7775771f36d2c900a224640089f781a7d5b3440a 100644
--- a/documentation/ref-manual/terms.rst
+++ b/documentation/ref-manual/terms.rst
@@ -417,7 +417,7 @@ universal, the list includes them just in case:
    :term:`Source Directory`
      This term refers to the directory structure
      created as a result of creating a local copy of the ``poky`` Git
-     repository ``git://git.yoctoproject.org/poky`` or expanding a
+     repository ``https://git.yoctoproject.org/poky`` or expanding a
      released ``poky`` tarball.
 
      .. note::
@@ -458,7 +458,7 @@ universal, the list includes them just in case:
 
      It is important to understand the differences between the Source
      Directory created by unpacking a released tarball as compared to
-     cloning ``git://git.yoctoproject.org/poky``. When you unpack a
+     cloning ``https://git.yoctoproject.org/poky``. When you unpack a
      tarball, you have an exact copy of the files based on the time of
      release --- a fixed release point. Any changes you make to your local
      files in the Source Directory are on top of the release and will

---
base-commit: 27ff9612266e4329d8d378de9f3be1a635557406
change-id: 20261229-b4-scarthgap-git-https-c1f2388d8223

Best regards,
-- 
Andrew Bradford <andrew.bradford@konsulko.com>


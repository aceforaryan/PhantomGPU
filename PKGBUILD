# Maintainer: Aryan Kumar Mishra <aryan.k.mishra.24@gmail.com>
pkgname=phantom-gpu
pkgver=1.1.0
pkgrel=1
pkgdesc="A CLI tool to dynamically disconnect NVIDIA GPUs from the PCI bus to save battery."
arch=('any')
url="https://github.com/aceforaryan/PhantomGPU"
license=('MIT')
depends=('bash' 'psmisc' 'pciutils' 'kmod' 'systemd' 'util-linux')
source=("${pkgname}-${pkgver}.tar.gz::https://github.com/aceforaryan/PhantomGPU/archive/refs/tags/v${pkgver}.tar.gz"
        "LICENSE")
sha256sums=('62a825fa9869c54657e6bfccad9bf00935bed04f0ac9134e10620af2afff19c3'
            '9696a4b9b422f1345af95c8d4dccc0a643909355c60d6802c253d3fa1338af88')

package() {
    cd "PhantomGPU-${pkgver}"
    install -Dm755 "phantom-gpu" "${pkgdir}/usr/bin/phantom-gpu"
    install -Dm644 "../LICENSE" "${pkgdir}/usr/share/licenses/${pkgname}/LICENSE"
}

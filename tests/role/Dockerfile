ARG ROCKY_VERSION=8.10
FROM rockylinux/rockylinux:${ROCKY_VERSION}

# The package that holds the interpreter of the platform.
ARG PYTHON=python3.9

# Real systemd, the interpreter that Ansible needs on the target, and an active
# firewalld, which the role requires. The login prompt is masked: containers share
# the terminal of the host, and a second one would start as degraded. The
# service and its build packages are installed by the role under test, not by this image.
RUN dnf install -y systemd "$PYTHON" firewalld \
    && systemctl enable firewalld \
    && systemctl mask getty@tty1.service \
    && ln -s "/usr/bin/$PYTHON" /usr/local/bin/ansible-python \
    && dnf clean all

ENV container=docker
CMD ["/sbin/init"]

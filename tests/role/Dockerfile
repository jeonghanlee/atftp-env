ARG ROCKY_VERSION=8.10
FROM rockylinux/rockylinux:${ROCKY_VERSION}

# Real systemd, the interpreter that Ansible needs on the target, and an active
# firewalld, which the role requires. The service and its build packages are
# installed by the role under test, not by this image.
RUN dnf install -y systemd python3.9 firewalld \
    && systemctl enable firewalld \
    && dnf clean all

ENV container=docker
CMD ["/sbin/init"]

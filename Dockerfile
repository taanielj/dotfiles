FROM debian:bookworm
RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y git sudo && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash debian-dev && \
    echo "debian-dev ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/test && \
    chmod 0440 /etc/sudoers.d/test

COPY --chown=debian-dev:debian-dev . /home/debian-dev/dotfiles

USER debian-dev
# No ssh keys in the image, so fetch over https
RUN cd /home/debian-dev/dotfiles && \
    git remote set-url origin https://github.com/taanielj/dotfiles

ENV TERM=xterm-256color

CMD ["/bin/bash"]


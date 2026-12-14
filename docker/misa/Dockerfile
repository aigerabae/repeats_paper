# MISA (MIcroSAtellite identification tool), IPK Gatersleben, source release 25.08.2020
# Build (in the folder holding misa.pl, misa.ini and this Dockerfile):
#   docker build -t misa:20200825 .
# Then record the image ID:  docker inspect --format='{{.Id}}' misa:20200825
FROM perl:5.40-slim
COPY misa.pl misa.ini /opt/misa/
RUN chmod 755 /opt/misa/misa.pl && chmod 644 /opt/misa/misa.ini
ENV PATH=/opt/misa:$PATH
WORKDIR /opt/misa

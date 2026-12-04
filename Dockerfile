ARG DOCKER_MIRROR
ARG PIP_MIRROR

FROM ${DOCKER_MIRROR}/library/python:3.10

# ARG variables defined before FROM are only available in the global scope, so they must be re-declared after FROM to be accessible within the build stage.
ARG PIP_MIRROR
ARG DOCKER_MIRROR

RUN echo "Using mirror / Docker : ${DOCKER_MIRROR} & PIP : ${PIP_MIRROR}"

WORKDIR /Warelio

# Set PYTHONPATH to ensure imports work from this root
ENV PYTHONPATH="/Warelio"

COPY . .

RUN pip install --index-url "${PIP_MIRROR}" -r req.txt --no-cache-dir

# just for documentation
EXPOSE 8001

# set permissions for shell scripts
RUN chmod +x /Warelio/entrypoint.sh \
    && chmod +x /Warelio/bashes/start_django.sh \
    && chmod +x /Warelio/bashes/start_pubsub_subscriber.sh

# st the entrypoint to the script
#ENTRYPOINT ["/Warelio/entrypoint.sh"]
ENTRYPOINT ["/bin/bash", "/Warelio/entrypoint.sh"]
# Build with repository root as context and SERVICE_DIR set to a backend folder.
# Example: docker build -f docker/backend.Dockerfile --build-arg SERVICE_DIR=authService --build-arg SERVICE_PORT=3001 .
FROM node:20-alpine
ARG SERVICE_DIR
ARG SERVICE_PORT=3001
ENV NODE_ENV=production
WORKDIR /app
COPY backend/${SERVICE_DIR}/package*.json ./
RUN if [ -f package-lock.json ]; then npm ci --omit=dev; else npm install --omit=dev; fi \
 && npm cache clean --force
COPY backend/${SERVICE_DIR}/ ./
ENV PORT=${SERVICE_PORT}
EXPOSE ${SERVICE_PORT}
USER node
CMD ["npm", "start"]

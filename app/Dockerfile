# Use small Node.js base image
FROM node:18-alpine

# Create app directory
WORKDIR /usr/src/app

# Install dependencies
COPY package.json ./
RUN npm install --only=production

# Copy source
COPY src ./src

# Expose port
EXPOSE 3000

# Run app
CMD ["npm", "start"]
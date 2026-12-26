FROM eclipse-temurin:21-jre
WORKDIR /app
COPY target/payments-1.0.jar app.jar
USER 10001
CMD ["java", "-jar", "app.jar", "2500"]

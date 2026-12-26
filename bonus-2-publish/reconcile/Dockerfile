FROM python:3.13-slim
WORKDIR /app

# сначала то, что меняется редко
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# потом то, что меняется каждый день
COPY reconcile.py .

# дальше работаем не под root
USER 10001

CMD ["python", "reconcile.py", "/data/payments.csv", "/data/partner_statement.csv"]

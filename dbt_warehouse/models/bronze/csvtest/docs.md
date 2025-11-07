{% docs customers_desc %}

Orders can be one of the following statuses:

| status         | description                                                               |
|----------------|---------------------------------------------------------------------------|
| id             | The primary key for this table                                            |
| name           | The name of the customer                                                  |
| email          | The email of the customer                                                 |



{% enddocs %}

{% docs orders_desc %}

Orders can be one of the following statuses:

| status         | description                                                               |
|----------------|---------------------------------------------------------------------------|
| id             | The primary key for this table                                            |
| customer_id    | The ID of the customer who placed the order                               |
| product        | The product that was ordered                                              |
| quantity       | The quantity of the product that was ordered                              |


{% enddocs %}
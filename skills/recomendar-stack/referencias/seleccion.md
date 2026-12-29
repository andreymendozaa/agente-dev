# Guía de selección de tecnología

No hay stack por defecto. Tampoco versiones fijas: se elige la versión con soporte largo vigente y se confirma en la documentación oficial.

## Orden de decisión
1. Lo **exigido** en los requisitos.
2. Lo que ya usa el **código existente**.
3. Lo que la **persona o el equipo domina** y tendrá que explicar o mantener.
4. El **tipo de problema**.
5. El **tiempo**: con pocas horas gana lo que trae más resuelto.

Con empate, lo más conocido y sencillo. No mezcles dos tecnologías nuevas para la persona en una entrega con límite.

## Backend
| Si el proyecto... | Buena opción | Cuidado con |
|---|---|---|
| Tiene muchas reglas, roles y transacciones | Java + Spring Boot, o C# + ASP.NET Core | Más archivos y arranque más lento |
| Vive en un entorno Microsoft o usa SQL Server | C# + ASP.NET Core + EF Core | Migraciones revisadas, no automáticas |
| Comparte lenguaje y tipos con el frontend | Node + NestJS o Fastify, con TypeScript | Validar también en ejecución, no solo con tipos |
| Trabaja con datos, IA o cálculo | Python + FastAPI | Definir bien la estructura y el acceso a datos |
| Es sobre todo administración y formularios | Django, o Laravel | Acoplarse demasiado al framework |
| Necesita alta concurrencia con poca memoria | Go | Más código para lo común |

## Frontend
| Si la interfaz... | Buena opción |
|---|---|
| Es una aplicación interactiva con sesión | React + Vite, o Vue + Vite, con TypeScript |
| Es grande, con muchos formularios y equipo que quiere una estructura fija | Angular |
| Necesita aparecer en buscadores o cargar contenido público rápido | Next.js, Nuxt o SvelteKit |
| Es administración sencilla | Plantillas del servidor (Django, Laravel, Razor), con poco JavaScript |

## Base de datos
| Si los datos... | Buena opción |
|---|---|
| Son relacionales y no hay exigencia | PostgreSQL |
| Se piden en MySQL o el equipo ya lo usa | MySQL |
| Viven en un entorno Microsoft | SQL Server |
| Son documentos de forma variable, sin relaciones fuertes | MongoDB |
| Son de una demostración pequeña de un solo usuario | SQLite |

Si hay dinero, reservas, cupos o inventario, elige una relacional.

## Equivalencias para trabajar igual en todas
| Necesidad | Java | .NET | Node | Python | PHP |
|---|---|---|---|---|---|
| Migraciones | Flyway | EF Core Migrations | Prisma, Drizzle o TypeORM | Alembic o Django | Laravel |
| Validación | Bean Validation | DataAnnotations o FluentValidation | Zod o class-validator | Pydantic | Form Requests |
| Hash de contraseña | Spring Security | ASP.NET Core Identity | argon2 o bcrypt | argon2-cffi o Django | `password_hash` |
| Pruebas | JUnit + Testcontainers | xUnit + WebApplicationFactory | Vitest o Jest + Supertest | pytest | Pest o PHPUnit |
| OpenAPI | springdoc | integrado o Swashbuckle | NestJS Swagger o Fastify Swagger | integrado en FastAPI | Scramble o L5-Swagger |
| Auditoría de dependencias | OWASP Dependency-Check | `dotnet list package --vulnerable` | `npm audit` | `pip-audit` | `composer audit` |

Pruebas de frontend: Vitest + Testing Library, o las propias de Angular. De punta a punta: Playwright, si queda tiempo.

## Señales de que la elección es mala
- La justificación es "es lo más moderno" o "es lo que se usó la vez pasada".
- Hace falta una pieza extra (cola, caché, segundo backend) que ningún requisito pide.
- La persona no podría explicarla en una sustentación.
- La versión no tiene soporte o dos piezas no son compatibles.

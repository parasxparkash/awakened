# Test Suite Documentation

This directory contains comprehensive tests for the Starseed Network application.

## Test Structure

```
test/
├── unit/              # Unit tests for individual modules
│   ├── lib/          # Library function tests
│   └── components/   # Component tests
├── integration/       # Integration tests
│   ├── auth/         # Authentication flow tests
│   ├── database/     # Database function tests
│   ├── posts/        # Post operations tests
│   ├── routes/       # Route/API tests
│   └── security/     # Security tests
├── e2e/              # End-to-end tests
├── utils/             # Test utilities and mocks
└── setup.ts          # Test setup configuration
```

## Running Tests

### All Tests
```bash
npm test
```

### Watch Mode
```bash
npm run test:watch
```

### Unit Tests Only
```bash
npm run test:unit
```

### Integration Tests Only
```bash
npm run test:integration
```

### E2E Tests
```bash
npm run test:e2e
```

### Coverage Report
```bash
npm run test:coverage
```

### Test UI (Vitest UI)
```bash
npm run test:ui
```

## Test Categories

### Unit Tests
- **lib/utils.test.ts**: Time formatting, member count formatting
- **lib/sanitize.test.ts**: Input sanitization and XSS prevention
- **lib/crypto.test.ts**: Cryptographic functions (anon hash, tripcode)
- **lib/auth.test.ts**: Authentication validation functions
- **lib/stores.test.ts**: Svelte store tests
- **components/**: Individual component tests

### Integration Tests
- **auth-flow.test.ts**: Complete authentication flows
- **functions.test.ts**: Database function integration
- **post-operations.test.ts**: Post creation and management
- **security.test.ts**: Security and validation tests

### E2E Tests
- **app.spec.ts**: Full user flows and UI interactions

## Writing New Tests

### Unit Test Example
```typescript
import { describe, it, expect } from 'vitest';
import { formatTime } from '$lib/utils';

describe('formatTime', () => {
  it('should format time correctly', () => {
    expect(formatTime(new Date())).toBe('now');
  });
});
```

### Component Test Example
```typescript
import { render, screen } from '@testing-library/svelte';
import MyComponent from '$components/MyComponent.svelte';

describe('MyComponent', () => {
  it('should render', () => {
    render(MyComponent);
    expect(screen.getByText('Hello')).toBeInTheDocument();
  });
});
```

### Integration Test Example
```typescript
import { describe, it, expect } from 'vitest';
import { supabase } from '$lib/supabase';

describe('Database Integration', () => {
  it('should fetch data', async () => {
    const { data, error } = await supabase.from('table').select();
    expect(error).toBeNull();
    expect(data).toBeDefined();
  });
});
```

## Test Utilities

### Mocks
Located in `test/utils/mocks.ts`:
- `createMockSupabaseClient()`: Mock Supabase client
- `mockUser`: Mock user data
- `mockPost`: Mock post data
- `mockThread`: Mock thread data
- `mockBoard`: Mock board data

### Setup
The `test/setup.ts` file configures:
- Testing Library matchers
- DOM cleanup
- Browser API mocks (matchMedia, IntersectionObserver, etc.)
- Crypto API mocks

## Coverage Goals

- **Unit Tests**: >80% coverage
- **Integration Tests**: >70% coverage
- **E2E Tests**: Critical user flows

## CI/CD Integration

Tests run automatically on:
- Pull requests
- Commits to main branch
- Pre-deployment checks

## Debugging Tests

### Vitest Debug Mode
```bash
npm run test:watch -- --reporter=verbose
```

### Playwright Debug Mode
```bash
npm run test:e2e -- --debug
```

### VS Code Debugging
Use the built-in debugger with breakpoints in test files.

## Best Practices

1. **Isolation**: Each test should be independent
2. **Cleanup**: Clean up after each test
3. **Mocking**: Mock external dependencies
4. **Descriptive Names**: Use clear test descriptions
5. **Arrange-Act-Assert**: Structure tests clearly
6. **Edge Cases**: Test boundary conditions
7. **Error Cases**: Test error handling
8. **Security**: Include security-focused tests

## Troubleshooting

### Tests failing with "Cannot find module"
- Run `npm install` to ensure all dependencies are installed
- Check that paths use `$lib` alias correctly

### Component tests not rendering
- Ensure Svelte components are properly imported
- Check that test setup includes necessary mocks

### E2E tests timing out
- Ensure dev server is running on correct port
- Check network connectivity
- Increase timeout if needed

### Database tests failing
- Ensure test database is configured
- Check that migrations are applied
- Verify RLS policies allow test operations
